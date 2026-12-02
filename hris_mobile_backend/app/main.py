from contextlib import asynccontextmanager
import json

from fastapi import Depends, FastAPI, HTTPException, Query, status
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import desc, or_, select
from sqlalchemy.orm import Session

from .database import Base, SessionLocal, engine, get_db
from .ml.turnover_model import turnover_model
from .models import Employee, RetentionFollowUp, TurnoverPrediction, User
from .schemas import (
    DashboardSummary,
    EmployeeOut,
    FollowUpCreate,
    FollowUpOut,
    LoginRequest,
    LoginResponse,
    ReportSummary,
    RiskDistribution,
)
from .seed import hash_password, seed_initial_data
from .services.firestore_sync import firestore_sync


@asynccontextmanager
async def lifespan(_: FastAPI):
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        seed_initial_data(db)
    finally:
        db.close()
    yield


app = FastAPI(
    title="HRIS Mobile Backend API",
    description="Backend REST API untuk Prediksi Turnover (Random Forest) dan Retensi Karyawan.",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


def _latest_prediction(db: Session, employee_id: int) -> TurnoverPrediction | None:
    return db.scalar(
        select(TurnoverPrediction)
        .where(TurnoverPrediction.employee_id == employee_id)
        .order_by(desc(TurnoverPrediction.predicted_at), desc(TurnoverPrediction.id))
        .limit(1)
    )


def _to_employee_out(db: Session, emp: Employee) -> EmployeeOut:
    pred = _latest_prediction(db, emp.id)
    if pred is None:
        res = turnover_model.predict(
            emp.tenure_months,
            emp.overtime_hours,
            emp.satisfaction_score,
            emp.promotion_last_2yrs,
        )
        score = res.risk_score
        label = res.risk_label
        factors = res.factors
    else:
        score = pred.risk_score
        label = pred.risk_label
        factors = json.loads(pred.factors_json)

    return EmployeeOut(
        id=emp.employee_code,
        name=emp.name,
        dept=emp.dept,
        position=emp.position,
        tenure=emp.tenure_label,
        risk=f"{round(score)}%",
        risk_score=score,
        risk_label=label,
        factors=factors,
        overtime_hours=emp.overtime_hours,
        satisfaction_score=emp.satisfaction_score,
        promotion_last_2yrs=emp.promotion_last_2yrs,
    )


@app.get("/health")
def health_check():
    return {
        "status": "ok",
        "firestore_sync_enabled": firestore_sync.is_enabled,
    }


@app.post("/api/auth/login", response_model=LoginResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    identifier = payload.identifier.strip().lower()
    user = db.scalar(
        select(User).where(
            or_(User.username == identifier, User.email == identifier)
        )
    )
    if user is None or user.password_hash != hash_password(payload.password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Email/username atau kata sandi tidak valid.",
        )
    return LoginResponse(
        username=user.username,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        message="Login berhasil",
    )


@app.get("/api/dashboard", response_model=DashboardSummary)
def get_dashboard(db: Session = Depends(get_db)):
    employees = db.scalars(select(Employee)).all()
    total = len(employees)
    low = medium = high = 0
    for emp in employees:
        out = _to_employee_out(db, emp)
        if out.risk_label == "Tinggi":
            high += 1
        elif out.risk_label == "Sedang":
            medium += 1
        else:
            low += 1

    follow_up_count = len(db.scalars(select(RetentionFollowUp.id)).all())

    def pct(count: int) -> float:
        return round((count / total) * 100.0, 1) if total > 0 else 0.0

    return DashboardSummary(
        total_employees=total,
        high_risk_count=high,
        follow_up_count=follow_up_count,
        low_risk_count=low,
        distribution=RiskDistribution(
            low_count=low,
            medium_count=medium,
            high_count=high,
            low_percent=pct(low),
            medium_percent=pct(medium),
            high_percent=pct(high),
        ),
    )


@app.get("/api/employees", response_model=list[EmployeeOut])
def list_employees(
    q: str = Query(default="", description="Filter nama atau ID karyawan"),
    db: Session = Depends(get_db),
):
    stmt = select(Employee).order_by(Employee.employee_code)
    employees = db.scalars(stmt).all()
    query = q.strip().lower()
    if query:
        employees = [
            e
            for e in employees
            if query in e.name.lower() or query in e.employee_code.lower()
        ]
    return [_to_employee_out(db, e) for e in employees]


@app.get("/api/employees/{employee_code}", response_model=EmployeeOut)
def get_employee(employee_code: str, db: Session = Depends(get_db)):
    emp = db.scalar(
        select(Employee).where(Employee.employee_code == employee_code)
    )
    if emp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Karyawan tidak ditemukan.",
        )
    return _to_employee_out(db, emp)


@app.get("/api/predictions", response_model=list[EmployeeOut])
def list_predictions(db: Session = Depends(get_db)):
    employees = db.scalars(select(Employee)).all()
    items = [_to_employee_out(db, e) for e in employees]
    items.sort(key=lambda item: item.risk_score, reverse=True)
    return items


@app.post(
    "/api/predictions/{employee_code}/recalculate",
    response_model=EmployeeOut,
)
def recalculate_prediction(employee_code: str, db: Session = Depends(get_db)):
    emp = db.scalar(
        select(Employee).where(Employee.employee_code == employee_code)
    )
    if emp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Karyawan tidak ditemukan.",
        )

    res = turnover_model.predict(
        tenure_months=emp.tenure_months,
        overtime_hours=emp.overtime_hours,
        satisfaction_score=emp.satisfaction_score,
        promotion_last_2yrs=emp.promotion_last_2yrs,
    )
    pred = TurnoverPrediction(
        employee_id=emp.id,
        risk_score=res.risk_score,
        risk_label=res.risk_label,
        factors_json=json.dumps(res.factors, ensure_ascii=False),
    )
    db.add(pred)
    db.commit()

    firestore_sync.sync_document(
        "turnover_predictions",
        emp.employee_code,
        {
            "employee_code": emp.employee_code,
            "name": emp.name,
            "risk_score": res.risk_score,
            "risk_label": res.risk_label,
            "factors": res.factors,
        },
    )
    return _to_employee_out(db, emp)


@app.get("/api/follow-ups", response_model=list[FollowUpOut])
def list_follow_ups(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(RetentionFollowUp).order_by(desc(RetentionFollowUp.id))
    ).all()
    return [
        FollowUpOut(
            id=row.id,
            employee_code=row.employee.employee_code,
            employee_name=row.employee.name,
            action_type=row.action_type,
            responsible=row.responsible,
            follow_up_date=row.follow_up_date,
            notes=row.notes,
            status=row.status,
            created_at=row.created_at,
        )
        for row in rows
    ]


@app.post(
    "/api/follow-ups",
    response_model=FollowUpOut,
    status_code=status.HTTP_201_CREATED,
)
def create_follow_up(payload: FollowUpCreate, db: Session = Depends(get_db)):
    emp = db.scalar(
        select(Employee).where(Employee.employee_code == payload.employee_code)
    )
    if emp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Karyawan tidak ditemukan.",
        )

    row = RetentionFollowUp(
        employee_id=emp.id,
        action_type=payload.action_type,
        responsible=payload.responsible.strip(),
        follow_up_date=payload.follow_up_date,
        notes=payload.notes.strip(),
        status="Terjadwal",
    )
    db.add(row)
    db.commit()
    db.refresh(row)

    firestore_sync.sync_document(
        "retention_follow_ups",
        str(row.id),
        {
            "id": row.id,
            "employee_code": emp.employee_code,
            "employee_name": emp.name,
            "action_type": row.action_type,
            "responsible": row.responsible,
            "follow_up_date": row.follow_up_date,
            "notes": row.notes,
            "status": row.status,
        },
    )

    return FollowUpOut(
        id=row.id,
        employee_code=emp.employee_code,
        employee_name=emp.name,
        action_type=row.action_type,
        responsible=row.responsible,
        follow_up_date=row.follow_up_date,
        notes=row.notes,
        status=row.status,
        created_at=row.created_at,
    )


@app.get("/api/reports/summary", response_model=ReportSummary)
def get_report_summary(db: Session = Depends(get_db)):
    dash = get_dashboard(db)
    follow_ups = db.scalars(select(RetentionFollowUp)).all()
    pending = sum(1 for f in follow_ups if f.status != "Selesai")
    return ReportSummary(
        total_employees=dash.total_employees,
        low_risk_count=dash.distribution.low_count,
        medium_risk_count=dash.distribution.medium_count,
        high_risk_count=dash.distribution.high_count,
        total_follow_ups=len(follow_ups),
        pending_follow_ups=pending,
        firestore_sync_enabled=firestore_sync.is_enabled,
    )
