from contextlib import asynccontextmanager
from datetime import datetime, timezone
import json
import secrets

from fastapi import Depends, FastAPI, HTTPException, Query, status
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import desc, inspect, or_, select, text
from sqlalchemy.orm import Session

from .database import Base, SessionLocal, engine, get_db
from .ml.turnover_model import ModelConfig, turnover_model
from .models import (
    ActionType,
    Department,
    DeviceToken,
    Employee,
    ModelSetting,
    NotificationLog,
    Position,
    RetentionFollowUp,
    TurnoverPrediction,
    User,
)
from .schemas import (
    ActionTypeCreate,
    ActionTypeOut,
    ActionTypeUpdate,
    AdminOverviewOut,
    AdminUserCreate,
    AdminUserOut,
    AdminUserUpdate,
    BatchRecalculateOut,
    DashboardSummary,
    DepartmentCreate,
    DepartmentOut,
    DepartmentUpdate,
    DeviceTokenRegister,
    EmployeeCreate,
    EmployeeOut,
    EmployeeUpdate,
    FeatureImportanceOut,
    FirebaseSyncRequest,
    FollowUpCreate,
    FollowUpOut,
    FollowUpStatusUpdate,
    LoginRequest,
    LoginResponse,
    ModelInfoOut,
    ModelSettingOut,
    ModelSettingUpdate,
    NotificationOut,
    NotificationSendRequest,
    PositionCreate,
    PositionOut,
    PositionUpdate,
    PredictionHistoryOut,
    RegisterRequest,
    ReportSummary,
    RiskDistribution,
    SimulationRequest,
    SimulationResponse,
)
from .seed import format_tenure_label, hash_password, seed_initial_data
from .services.firestore_sync import firestore_sync


def _ensure_schema_upgrades() -> None:
    """Tambahkan kolom baru pada tabel users yang sudah ada tanpa menghapus data."""
    inspector = inspect(engine)
    if "users" not in inspector.get_table_names():
        return
    existing_cols = {col["name"] for col in inspector.get_columns("users")}
    with engine.begin() as conn:
        if "firebase_uid" not in existing_cols:
            conn.execute(text("ALTER TABLE users ADD COLUMN firebase_uid VARCHAR(128)"))
        if "email_verified" not in existing_cols:
            conn.execute(
                text(
                    "ALTER TABLE users ADD COLUMN email_verified BOOLEAN NOT NULL DEFAULT FALSE"
                )
            )


@asynccontextmanager
async def lifespan(_: FastAPI):
    Base.metadata.create_all(bind=engine)
    _ensure_schema_upgrades()
    db = SessionLocal()
    try:
        seed_initial_data(db)
    finally:
        db.close()
    yield


app = FastAPI(
    title="HRIS Mobile Backend API",
    description="Backend REST API untuk Prediksi Turnover (Random Forest), Retensi Karyawan, Sinkronisasi Cloud Firestore, dan Notifikasi FCM.",
    version="2.0.0",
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
        tenure_months=emp.tenure_months,
        risk=f"{round(score)}%",
        risk_score=score,
        risk_label=label,
        factors=factors,
        overtime_hours=emp.overtime_hours,
        satisfaction_score=emp.satisfaction_score,
        promotion_last_2yrs=emp.promotion_last_2yrs,
    )


def _record_and_push_notification(
    db: Session,
    *,
    title: str,
    body: str,
    category: str = "info",
    employee_code: str | None = None,
) -> tuple[NotificationLog, int]:
    notif = NotificationLog(
        title=title,
        body=body,
        category=category,
        employee_code=employee_code,
        is_read=False,
    )
    db.add(notif)
    db.commit()
    db.refresh(notif)

    firestore_sync.sync_document(
        "notifications",
        str(notif.id),
        {
            "id": notif.id,
            "title": notif.title,
            "body": notif.body,
            "category": notif.category,
            "employee_code": notif.employee_code,
            "is_read": notif.is_read,
            "created_at": notif.created_at.isoformat(),
        },
    )

    tokens = list(db.scalars(select(DeviceToken.fcm_token)).all())
    sent_count = firestore_sync.send_push_notification(
        tokens=tokens,
        title=title,
        body=body,
        data={
            "notification_id": str(notif.id),
            "category": category,
            "employee_code": employee_code or "",
        },
    )
    return notif, sent_count


def _sync_employee_and_prediction(
    emp: Employee, score: float, label: str, factors: list[str]
) -> None:
    firestore_sync.sync_document(
        "employees",
        emp.employee_code,
        {
            "employee_code": emp.employee_code,
            "name": emp.name,
            "dept": emp.dept,
            "position": emp.position,
            "tenure_months": emp.tenure_months,
            "tenure_label": emp.tenure_label,
            "overtime_hours": emp.overtime_hours,
            "satisfaction_score": emp.satisfaction_score,
            "promotion_last_2yrs": emp.promotion_last_2yrs,
            "risk_score": score,
            "risk_label": label,
        },
    )
    firestore_sync.sync_document(
        "turnover_predictions",
        emp.employee_code,
        {
            "employee_code": emp.employee_code,
            "name": emp.name,
            "dept": emp.dept,
            "risk_score": score,
            "risk_label": label,
            "factors": factors,
        },
    )


@app.get("/health")
def health_check():
    return {
        "status": "ok",
        "firestore_sync_enabled": firestore_sync.is_enabled,
    }


# ---------------------------------------------------------------------------
# Authentication & Firebase User Sync
# ---------------------------------------------------------------------------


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
        uid=user.firebase_uid,
        email_verified=user.email_verified,
        message="Login berhasil",
    )


@app.post(
    "/api/auth/register",
    response_model=LoginResponse,
    status_code=status.HTTP_201_CREATED,
)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    email = payload.email.strip().lower()
    existing = db.scalar(select(User).where(User.email == email))
    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Email sudah terdaftar.",
        )

    base_username = email.split("@")[0]
    username = base_username
    suffix = 1
    while db.scalar(select(User).where(User.username == username)) is not None:
        username = f"{base_username}{suffix}"
        suffix += 1

    user = User(
        username=username,
        email=email,
        password_hash=hash_password(payload.password),
        full_name=payload.full_name.strip(),
        role=payload.role.strip(),
        firebase_uid=payload.firebase_uid,
        email_verified=payload.email_verified,
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    firestore_sync.sync_document(
        "users",
        user.firebase_uid or user.email,
        {
            "uid": user.firebase_uid or "",
            "username": user.username,
            "email": user.email,
            "full_name": user.full_name,
            "role": user.role,
            "email_verified": user.email_verified,
        },
    )

    return LoginResponse(
        username=user.username,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        uid=user.firebase_uid,
        email_verified=user.email_verified,
        message="Pendaftaran berhasil",
    )


@app.post("/api/auth/firebase-sync", response_model=LoginResponse)
def firebase_sync_user(payload: FirebaseSyncRequest, db: Session = Depends(get_db)):
    email = payload.email.strip().lower()
    user = db.scalar(
        select(User).where(
            or_(User.firebase_uid == payload.uid, User.email == email)
        )
    )
    if user is None:
        base_username = email.split("@")[0]
        username = base_username
        suffix = 1
        while db.scalar(select(User).where(User.username == username)) is not None:
            username = f"{base_username}{suffix}"
            suffix += 1

        user = User(
            username=username,
            email=email,
            password_hash=hash_password(secrets.token_hex(16)),
            full_name=payload.full_name.strip() or username,
            role=payload.role.strip(),
            firebase_uid=payload.uid,
            email_verified=payload.email_verified,
        )
        db.add(user)
    else:
        user.firebase_uid = payload.uid
        user.email_verified = payload.email_verified
        if payload.full_name.strip():
            user.full_name = payload.full_name.strip()

    db.commit()
    db.refresh(user)

    firestore_sync.sync_document(
        "users",
        payload.uid,
        {
            "uid": payload.uid,
            "username": user.username,
            "email": user.email,
            "full_name": user.full_name,
            "role": user.role,
            "email_verified": user.email_verified,
        },
    )

    return LoginResponse(
        username=user.username,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        uid=user.firebase_uid,
        email_verified=user.email_verified,
        message="Sinkronisasi akun Firebase berhasil",
    )


# ---------------------------------------------------------------------------
# Dashboard
# ---------------------------------------------------------------------------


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
    unread_notifications = len(
        db.scalars(
            select(NotificationLog.id).where(NotificationLog.is_read.is_(False))
        ).all()
    )

    def pct(count: int) -> float:
        return round((count / total) * 100.0, 1) if total > 0 else 0.0

    return DashboardSummary(
        total_employees=total,
        high_risk_count=high,
        follow_up_count=follow_up_count,
        low_risk_count=low,
        unread_notifications=unread_notifications,
        distribution=RiskDistribution(
            low_count=low,
            medium_count=medium,
            high_count=high,
            low_percent=pct(low),
            medium_percent=pct(medium),
            high_percent=pct(high),
        ),
    )


# ---------------------------------------------------------------------------
# Employees (Full CRUD)
# ---------------------------------------------------------------------------


@app.get("/api/employees", response_model=list[EmployeeOut])
def list_employees(
    q: str = Query(default="", description="Filter nama atau ID karyawan"),
    dept: str = Query(default="", description="Filter departemen"),
    risk_label: str = Query(default="", description="Filter kategori risiko"),
    db: Session = Depends(get_db),
):
    stmt = select(Employee).order_by(Employee.employee_code)
    employees = db.scalars(stmt).all()
    query = q.strip().lower()
    dept_filter = dept.strip().lower()
    risk_filter = risk_label.strip().lower()

    results: list[EmployeeOut] = []
    for e in employees:
        if query and query not in e.name.lower() and query not in e.employee_code.lower():
            continue
        if dept_filter and e.dept.lower() != dept_filter:
            continue
        out = _to_employee_out(db, e)
        if risk_filter and out.risk_label.lower() != risk_filter:
            continue
        results.append(out)
    return results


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


@app.post(
    "/api/employees",
    response_model=EmployeeOut,
    status_code=status.HTTP_201_CREATED,
)
def create_employee(payload: EmployeeCreate, db: Session = Depends(get_db)):
    code = payload.employee_code.strip().upper()
    existing = db.scalar(select(Employee).where(Employee.employee_code == code))
    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"ID karyawan {code} sudah terdaftar.",
        )

    emp = Employee(
        employee_code=code,
        name=payload.name.strip(),
        dept=payload.dept.strip(),
        position=payload.position.strip(),
        tenure_months=payload.tenure_months,
        tenure_label=format_tenure_label(payload.tenure_months),
        overtime_hours=payload.overtime_hours,
        satisfaction_score=payload.satisfaction_score,
        promotion_last_2yrs=payload.promotion_last_2yrs,
    )
    db.add(emp)
    db.flush()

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
    db.refresh(emp)

    _sync_employee_and_prediction(emp, res.risk_score, res.risk_label, res.factors)

    if res.risk_label == "Tinggi":
        _record_and_push_notification(
            db,
            title="Karyawan Baru Berisiko Turnover Tinggi",
            body=f"{emp.name} ({emp.employee_code}) memiliki estimasi risiko {round(res.risk_score)}%. Segera tinjau rencana retensi.",
            category="high_risk",
            employee_code=emp.employee_code,
        )

    return _to_employee_out(db, emp)


@app.put("/api/employees/{employee_code}", response_model=EmployeeOut)
def update_employee(
    employee_code: str, payload: EmployeeUpdate, db: Session = Depends(get_db)
):
    emp = db.scalar(
        select(Employee).where(Employee.employee_code == employee_code)
    )
    if emp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Karyawan tidak ditemukan.",
        )

    if payload.name is not None:
        emp.name = payload.name.strip()
    if payload.dept is not None:
        emp.dept = payload.dept.strip()
    if payload.position is not None:
        emp.position = payload.position.strip()
    if payload.tenure_months is not None:
        emp.tenure_months = payload.tenure_months
        emp.tenure_label = format_tenure_label(payload.tenure_months)
    if payload.overtime_hours is not None:
        emp.overtime_hours = payload.overtime_hours
    if payload.satisfaction_score is not None:
        emp.satisfaction_score = payload.satisfaction_score
    if payload.promotion_last_2yrs is not None:
        emp.promotion_last_2yrs = payload.promotion_last_2yrs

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
    db.refresh(emp)

    _sync_employee_and_prediction(emp, res.risk_score, res.risk_label, res.factors)

    if res.risk_label == "Tinggi":
        _record_and_push_notification(
            db,
            title="Pembaruan Risiko Turnover Tinggi",
            body=f"Data {emp.name} ({emp.employee_code}) diperbarui dengan estimasi risiko {round(res.risk_score)}%.",
            category="high_risk",
            employee_code=emp.employee_code,
        )

    return _to_employee_out(db, emp)


@app.delete("/api/employees/{employee_code}", status_code=status.HTTP_204_NO_CONTENT)
def delete_employee(employee_code: str, db: Session = Depends(get_db)):
    emp = db.scalar(
        select(Employee).where(Employee.employee_code == employee_code)
    )
    if emp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Karyawan tidak ditemukan.",
        )
    db.delete(emp)
    db.commit()
    firestore_sync.delete_document("employees", employee_code)
    firestore_sync.delete_document("turnover_predictions", employee_code)
    return None


# ---------------------------------------------------------------------------
# Predictions (Random Forest)
# ---------------------------------------------------------------------------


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

    _sync_employee_and_prediction(emp, res.risk_score, res.risk_label, res.factors)

    if res.risk_label == "Tinggi":
        _record_and_push_notification(
            db,
            title="Hasil Hitung Ulang: Risiko Tinggi",
            body=f"{emp.name} ({emp.employee_code}) masih berada pada kategori Risiko Tinggi ({round(res.risk_score)}%).",
            category="high_risk",
            employee_code=emp.employee_code,
        )

    return _to_employee_out(db, emp)


# ---------------------------------------------------------------------------
# Retention Follow-Ups (Full CRUD + Status)
# ---------------------------------------------------------------------------


@app.get("/api/follow-ups", response_model=list[FollowUpOut])
def list_follow_ups(
    employee_code: str = Query(default="", description="Filter kode karyawan"),
    db: Session = Depends(get_db),
):
    rows = db.scalars(
        select(RetentionFollowUp).order_by(desc(RetentionFollowUp.id))
    ).all()
    filter_code = employee_code.strip().upper()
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
        if not filter_code or row.employee.employee_code == filter_code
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
            "created_at": row.created_at.isoformat(),
        },
    )

    _record_and_push_notification(
        db,
        title="Tindak Lanjut Retensi Dijadwalkan",
        body=f"{row.action_type} untuk {emp.name} ({emp.employee_code}) pada {row.follow_up_date} oleh {row.responsible}.",
        category="follow_up",
        employee_code=emp.employee_code,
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


@app.patch("/api/follow-ups/{follow_up_id}/status", response_model=FollowUpOut)
def update_follow_up_status(
    follow_up_id: int,
    payload: FollowUpStatusUpdate,
    db: Session = Depends(get_db),
):
    row = db.get(RetentionFollowUp, follow_up_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Tindak lanjut tidak ditemukan.",
        )
    row.status = payload.status
    db.commit()
    db.refresh(row)

    firestore_sync.sync_document(
        "retention_follow_ups",
        str(row.id),
        {
            "id": row.id,
            "employee_code": row.employee.employee_code,
            "employee_name": row.employee.name,
            "action_type": row.action_type,
            "responsible": row.responsible,
            "follow_up_date": row.follow_up_date,
            "notes": row.notes,
            "status": row.status,
            "created_at": row.created_at.isoformat(),
        },
    )

    _record_and_push_notification(
        db,
        title="Status Tindak Lanjut Diperbarui",
        body=f"{row.action_type} untuk {row.employee.name} kini berstatus {row.status}.",
        category="follow_up",
        employee_code=row.employee.employee_code,
    )

    return FollowUpOut(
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


@app.delete("/api/follow-ups/{follow_up_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_follow_up(follow_up_id: int, db: Session = Depends(get_db)):
    row = db.get(RetentionFollowUp, follow_up_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Tindak lanjut tidak ditemukan.",
        )
    db.delete(row)
    db.commit()
    firestore_sync.delete_document("retention_follow_ups", str(follow_up_id))
    return None


# ---------------------------------------------------------------------------
# Notifications & FCM Device Tokens
# ---------------------------------------------------------------------------


@app.post("/api/notifications/register-token", status_code=status.HTTP_201_CREATED)
def register_device_token(
    payload: DeviceTokenRegister, db: Session = Depends(get_db)
):
    existing = db.scalar(
        select(DeviceToken).where(DeviceToken.fcm_token == payload.fcm_token)
    )
    now = datetime.now(timezone.utc)
    if existing is None:
        token_row = DeviceToken(
            user_email=payload.user_email.strip().lower(),
            fcm_token=payload.fcm_token.strip(),
            platform=payload.platform.strip().lower(),
            updated_at=now,
        )
        db.add(token_row)
    else:
        existing.user_email = payload.user_email.strip().lower()
        existing.platform = payload.platform.strip().lower()
        existing.updated_at = now
    db.commit()

    firestore_sync.sync_document(
        "device_tokens",
        payload.user_email.strip().lower(),
        {
            "user_email": payload.user_email.strip().lower(),
            "fcm_token": payload.fcm_token.strip(),
            "platform": payload.platform.strip().lower(),
        },
    )
    return {"status": "registered"}


@app.get("/api/notifications", response_model=list[NotificationOut])
def list_notifications(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(NotificationLog).order_by(desc(NotificationLog.id)).limit(50)
    ).all()
    return [
        NotificationOut(
            id=row.id,
            title=row.title,
            body=row.body,
            category=row.category,
            employee_code=row.employee_code,
            is_read=row.is_read,
            created_at=row.created_at,
        )
        for row in rows
    ]


@app.post(
    "/api/notifications/send",
    response_model=NotificationOut,
    status_code=status.HTTP_201_CREATED,
)
def send_notification(
    payload: NotificationSendRequest, db: Session = Depends(get_db)
):
    notif, sent_count = _record_and_push_notification(
        db,
        title=payload.title.strip(),
        body=payload.body.strip(),
        category=payload.category.strip(),
        employee_code=payload.employee_code,
    )
    return NotificationOut(
        id=notif.id,
        title=notif.title,
        body=notif.body,
        category=notif.category,
        employee_code=notif.employee_code,
        is_read=notif.is_read,
        created_at=notif.created_at,
        fcm_sent_count=sent_count,
    )


@app.patch("/api/notifications/{notification_id}/read", response_model=NotificationOut)
def mark_notification_read(notification_id: int, db: Session = Depends(get_db)):
    row = db.get(NotificationLog, notification_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Notifikasi tidak ditemukan.",
        )
    row.is_read = True
    db.commit()
    db.refresh(row)

    firestore_sync.sync_document(
        "notifications",
        str(row.id),
        {
            "id": row.id,
            "title": row.title,
            "body": row.body,
            "category": row.category,
            "employee_code": row.employee_code,
            "is_read": True,
            "created_at": row.created_at.isoformat(),
        },
    )
    return NotificationOut(
        id=row.id,
        title=row.title,
        body=row.body,
        category=row.category,
        employee_code=row.employee_code,
        is_read=row.is_read,
        created_at=row.created_at,
    )


# ---------------------------------------------------------------------------
# Reports
# ---------------------------------------------------------------------------


@app.get("/api/reports/summary", response_model=ReportSummary)
def get_report_summary(db: Session = Depends(get_db)):
    dash = get_dashboard(db)
    follow_ups = db.scalars(select(RetentionFollowUp)).all()
    pending = sum(1 for f in follow_ups if f.status != "Selesai")
    completed = sum(1 for f in follow_ups if f.status == "Selesai")
    total_notifs = len(db.scalars(select(NotificationLog.id)).all())
    return ReportSummary(
        total_employees=dash.total_employees,
        low_risk_count=dash.distribution.low_count,
        medium_risk_count=dash.distribution.medium_count,
        high_risk_count=dash.distribution.high_count,
        total_follow_ups=len(follow_ups),
        pending_follow_ups=pending,
        completed_follow_ups=completed,
        total_notifications=total_notifs,
        firestore_sync_enabled=firestore_sync.is_enabled,
    )


@app.patch("/api/notifications/read-all")
def mark_all_notifications_read(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(NotificationLog).where(NotificationLog.is_read.is_(False))
    ).all()
    for row in rows:
        row.is_read = True
        firestore_sync.sync_document(
            "notifications",
            str(row.id),
            {
                "id": row.id,
                "title": row.title,
                "body": row.body,
                "category": row.category,
                "employee_code": row.employee_code,
                "is_read": True,
                "created_at": row.created_at.isoformat(),
            },
        )
    db.commit()
    return {"updated": len(rows)}


@app.delete("/api/notifications/{notification_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_notification(notification_id: int, db: Session = Depends(get_db)):
    row = db.get(NotificationLog, notification_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Notifikasi tidak ditemukan.",
        )
    db.delete(row)
    db.commit()
    firestore_sync.delete_document("notifications", str(notification_id))
    return None


# ---------------------------------------------------------------------------
# Random Forest Model Info, Simulation, Batch Recalculate & History
# ---------------------------------------------------------------------------


@app.get("/api/predictions/model-info", response_model=ModelInfoOut)
def get_model_info():
    cfg = turnover_model.config
    m = turnover_model.metrics
    return ModelInfoOut(
        algorithm="Random Forest Classifier (scikit-learn)",
        accuracy=m.accuracy,
        precision=m.precision,
        recall=m.recall,
        f1_score=m.f1_score,
        train_samples=m.train_samples,
        test_samples=m.test_samples,
        n_estimators=cfg.n_estimators,
        max_depth=cfg.max_depth,
        high_risk_threshold=cfg.high_risk_threshold,
        medium_risk_threshold=cfg.medium_risk_threshold,
        overtime_warning_hours=cfg.overtime_warning_hours,
        low_satisfaction_threshold=cfg.low_satisfaction_threshold,
        feature_importances=[
            FeatureImportanceOut(feature=f.feature, importance=f.importance)
            for f in m.feature_importances
        ],
    )


@app.post("/api/predictions/simulate", response_model=SimulationResponse)
def simulate_prediction(payload: SimulationRequest):
    res = turnover_model.predict(
        tenure_months=payload.tenure_months,
        overtime_hours=payload.overtime_hours,
        satisfaction_score=payload.satisfaction_score,
        promotion_last_2yrs=payload.promotion_last_2yrs,
    )
    return SimulationResponse(
        risk_score=res.risk_score,
        risk_label=res.risk_label,
        factors=res.factors,
        recommendation=res.recommendation,
        high_risk_threshold=turnover_model.config.high_risk_threshold,
        medium_risk_threshold=turnover_model.config.medium_risk_threshold,
    )


@app.post("/api/predictions/recalculate-all", response_model=BatchRecalculateOut)
def recalculate_all_predictions(db: Session = Depends(get_db)):
    employees = db.scalars(select(Employee)).all()
    high = medium = low = 0
    for emp in employees:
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
        if res.risk_label == "Tinggi":
            high += 1
        elif res.risk_label == "Sedang":
            medium += 1
        else:
            low += 1
        _sync_employee_and_prediction(emp, res.risk_score, res.risk_label, res.factors)

    db.commit()
    return BatchRecalculateOut(
        recalculated_count=len(employees),
        high_risk_count=high,
        medium_risk_count=medium,
        low_risk_count=low,
        message=f"Berhasil menghitung ulang {len(employees)} karyawan dengan model Random Forest aktif.",
    )


@app.get(
    "/api/predictions/{employee_code}/history",
    response_model=list[PredictionHistoryOut],
)
def get_prediction_history(employee_code: str, db: Session = Depends(get_db)):
    emp = db.scalar(
        select(Employee).where(Employee.employee_code == employee_code)
    )
    if emp is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Karyawan tidak ditemukan.",
        )
    rows = db.scalars(
        select(TurnoverPrediction)
        .where(TurnoverPrediction.employee_id == emp.id)
        .order_by(desc(TurnoverPrediction.predicted_at), desc(TurnoverPrediction.id))
        .limit(15)
    ).all()
    return [
        PredictionHistoryOut(
            id=row.id,
            employee_code=emp.employee_code,
            risk_score=row.risk_score,
            risk_label=row.risk_label,
            factors=json.loads(row.factors_json),
            predicted_at=row.predicted_at,
        )
        for row in rows
    ]


# ---------------------------------------------------------------------------
# Master Data CRUD (Departments, Positions, Action Types)
# ---------------------------------------------------------------------------


@app.get("/api/master/departments", response_model=list[DepartmentOut])
def list_departments(
    active_only: bool = Query(default=False),
    db: Session = Depends(get_db),
):
    stmt = select(Department).order_by(Department.name)
    if active_only:
        stmt = stmt.where(Department.is_active.is_(True))
    rows = db.scalars(stmt).all()
    employees = db.scalars(select(Employee)).all()
    counts: dict[str, int] = {}
    for emp in employees:
        counts[emp.dept.lower()] = counts.get(emp.dept.lower(), 0) + 1
    return [
        DepartmentOut(
            id=r.id,
            code=r.code,
            name=r.name,
            description=r.description,
            is_active=r.is_active,
            employee_count=counts.get(r.name.lower(), 0),
        )
        for r in rows
    ]


@app.post(
    "/api/master/departments",
    response_model=DepartmentOut,
    status_code=status.HTTP_201_CREATED,
)
def create_department(payload: DepartmentCreate, db: Session = Depends(get_db)):
    code = payload.code.strip().upper()
    name = payload.name.strip()
    dup = db.scalar(
        select(Department).where(or_(Department.code == code, Department.name == name))
    )
    if dup is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Kode atau nama departemen sudah terdaftar.",
        )
    row = Department(
        code=code,
        name=name,
        description=payload.description.strip(),
        is_active=payload.is_active,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    firestore_sync.sync_document(
        "departments",
        str(row.id),
        {
            "id": row.id,
            "code": row.code,
            "name": row.name,
            "description": row.description,
            "is_active": row.is_active,
        },
    )
    return DepartmentOut(
        id=row.id,
        code=row.code,
        name=row.name,
        description=row.description,
        is_active=row.is_active,
        employee_count=0,
    )


@app.put("/api/master/departments/{dept_id}", response_model=DepartmentOut)
def update_department(
    dept_id: int, payload: DepartmentUpdate, db: Session = Depends(get_db)
):
    row = db.get(Department, dept_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Departemen tidak ditemukan.",
        )
    if payload.code is not None:
        row.code = payload.code.strip().upper()
    if payload.name is not None:
        row.name = payload.name.strip()
    if payload.description is not None:
        row.description = payload.description.strip()
    if payload.is_active is not None:
        row.is_active = payload.is_active
    db.commit()
    db.refresh(row)
    firestore_sync.sync_document(
        "departments",
        str(row.id),
        {
            "id": row.id,
            "code": row.code,
            "name": row.name,
            "description": row.description,
            "is_active": row.is_active,
        },
    )
    emp_count = len(
        db.scalars(select(Employee.id).where(Employee.dept == row.name)).all()
    )
    return DepartmentOut(
        id=row.id,
        code=row.code,
        name=row.name,
        description=row.description,
        is_active=row.is_active,
        employee_count=emp_count,
    )


@app.delete("/api/master/departments/{dept_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_department(dept_id: int, db: Session = Depends(get_db)):
    row = db.get(Department, dept_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Departemen tidak ditemukan.",
        )
    db.delete(row)
    db.commit()
    firestore_sync.delete_document("departments", str(dept_id))
    return None


@app.get("/api/master/positions", response_model=list[PositionOut])
def list_positions(
    department_name: str = Query(default=""),
    active_only: bool = Query(default=False),
    db: Session = Depends(get_db),
):
    stmt = select(Position).order_by(Position.department_name, Position.name)
    if active_only:
        stmt = stmt.where(Position.is_active.is_(True))
    rows = db.scalars(stmt).all()
    dept_filter = department_name.strip().lower()
    return [
        PositionOut(
            id=r.id,
            name=r.name,
            department_name=r.department_name,
            level=r.level,
            is_active=r.is_active,
        )
        for r in rows
        if not dept_filter or r.department_name.lower() == dept_filter
    ]


@app.post(
    "/api/master/positions",
    response_model=PositionOut,
    status_code=status.HTTP_201_CREATED,
)
def create_position(payload: PositionCreate, db: Session = Depends(get_db)):
    name = payload.name.strip()
    dup = db.scalar(select(Position).where(Position.name == name))
    if dup is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Nama jabatan sudah terdaftar.",
        )
    row = Position(
        name=name,
        department_name=payload.department_name.strip(),
        level=payload.level.strip(),
        is_active=payload.is_active,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    firestore_sync.sync_document(
        "positions",
        str(row.id),
        {
            "id": row.id,
            "name": row.name,
            "department_name": row.department_name,
            "level": row.level,
            "is_active": row.is_active,
        },
    )
    return PositionOut(
        id=row.id,
        name=row.name,
        department_name=row.department_name,
        level=row.level,
        is_active=row.is_active,
    )


@app.put("/api/master/positions/{pos_id}", response_model=PositionOut)
def update_position(
    pos_id: int, payload: PositionUpdate, db: Session = Depends(get_db)
):
    row = db.get(Position, pos_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Jabatan tidak ditemukan.",
        )
    if payload.name is not None:
        row.name = payload.name.strip()
    if payload.department_name is not None:
        row.department_name = payload.department_name.strip()
    if payload.level is not None:
        row.level = payload.level.strip()
    if payload.is_active is not None:
        row.is_active = payload.is_active
    db.commit()
    db.refresh(row)
    firestore_sync.sync_document(
        "positions",
        str(row.id),
        {
            "id": row.id,
            "name": row.name,
            "department_name": row.department_name,
            "level": row.level,
            "is_active": row.is_active,
        },
    )
    return PositionOut(
        id=row.id,
        name=row.name,
        department_name=row.department_name,
        level=row.level,
        is_active=row.is_active,
    )


@app.delete("/api/master/positions/{pos_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_position(pos_id: int, db: Session = Depends(get_db)):
    row = db.get(Position, pos_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Jabatan tidak ditemukan.",
        )
    db.delete(row)
    db.commit()
    firestore_sync.delete_document("positions", str(pos_id))
    return None


@app.get("/api/master/action-types", response_model=list[ActionTypeOut])
def list_action_types(
    active_only: bool = Query(default=False),
    db: Session = Depends(get_db),
):
    stmt = select(ActionType).order_by(ActionType.name)
    if active_only:
        stmt = stmt.where(ActionType.is_active.is_(True))
    rows = db.scalars(stmt).all()
    return [
        ActionTypeOut(
            id=r.id,
            name=r.name,
            description=r.description,
            default_priority=r.default_priority,
            is_active=r.is_active,
        )
        for r in rows
    ]


@app.post(
    "/api/master/action-types",
    response_model=ActionTypeOut,
    status_code=status.HTTP_201_CREATED,
)
def create_action_type(payload: ActionTypeCreate, db: Session = Depends(get_db)):
    name = payload.name.strip()
    dup = db.scalar(select(ActionType).where(ActionType.name == name))
    if dup is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Jenis tindakan retensi sudah terdaftar.",
        )
    row = ActionType(
        name=name,
        description=payload.description.strip(),
        default_priority=payload.default_priority,
        is_active=payload.is_active,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    firestore_sync.sync_document(
        "action_types",
        str(row.id),
        {
            "id": row.id,
            "name": row.name,
            "description": row.description,
            "default_priority": row.default_priority,
            "is_active": row.is_active,
        },
    )
    return ActionTypeOut(
        id=row.id,
        name=row.name,
        description=row.description,
        default_priority=row.default_priority,
        is_active=row.is_active,
    )


@app.put("/api/master/action-types/{action_id}", response_model=ActionTypeOut)
def update_action_type(
    action_id: int, payload: ActionTypeUpdate, db: Session = Depends(get_db)
):
    row = db.get(ActionType, action_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Jenis tindakan tidak ditemukan.",
        )
    if payload.name is not None:
        row.name = payload.name.strip()
    if payload.description is not None:
        row.description = payload.description.strip()
    if payload.default_priority is not None:
        row.default_priority = payload.default_priority
    if payload.is_active is not None:
        row.is_active = payload.is_active
    db.commit()
    db.refresh(row)
    firestore_sync.sync_document(
        "action_types",
        str(row.id),
        {
            "id": row.id,
            "name": row.name,
            "description": row.description,
            "default_priority": row.default_priority,
            "is_active": row.is_active,
        },
    )
    return ActionTypeOut(
        id=row.id,
        name=row.name,
        description=row.description,
        default_priority=row.default_priority,
        is_active=row.is_active,
    )


@app.delete(
    "/api/master/action-types/{action_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
def delete_action_type(action_id: int, db: Session = Depends(get_db)):
    row = db.get(ActionType, action_id)
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Jenis tindakan tidak ditemukan.",
        )
    db.delete(row)
    db.commit()
    firestore_sync.delete_document("action_types", str(action_id))
    return None


# ---------------------------------------------------------------------------
# Modul Admin (Overview, Users, Model Settings)
# ---------------------------------------------------------------------------


@app.get("/api/admin/overview", response_model=AdminOverviewOut)
def get_admin_overview(db: Session = Depends(get_db)):
    return AdminOverviewOut(
        departments_count=len(db.scalars(select(Department.id)).all()),
        positions_count=len(db.scalars(select(Position.id)).all()),
        action_types_count=len(db.scalars(select(ActionType.id)).all()),
        users_count=len(db.scalars(select(User.id)).all()),
        employees_count=len(db.scalars(select(Employee.id)).all()),
        follow_ups_count=len(db.scalars(select(RetentionFollowUp.id)).all()),
        predictions_count=len(db.scalars(select(TurnoverPrediction.id)).all()),
        notifications_count=len(db.scalars(select(NotificationLog.id)).all()),
        model_accuracy=turnover_model.metrics.accuracy,
        firestore_sync_enabled=firestore_sync.is_enabled,
    )


@app.get("/api/admin/users", response_model=list[AdminUserOut])
def list_admin_users(db: Session = Depends(get_db)):
    rows = db.scalars(select(User).order_by(User.id)).all()
    return [
        AdminUserOut(
            id=u.id,
            username=u.username,
            email=u.email,
            full_name=u.full_name,
            role=u.role,
            email_verified=u.email_verified,
        )
        for u in rows
    ]


@app.post(
    "/api/admin/users",
    response_model=AdminUserOut,
    status_code=status.HTTP_201_CREATED,
)
def create_admin_user(payload: AdminUserCreate, db: Session = Depends(get_db)):
    email = payload.email.strip().lower()
    existing = db.scalar(select(User).where(User.email == email))
    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Email pengguna sudah terdaftar.",
        )
    base_username = email.split("@")[0]
    username = base_username
    suffix = 1
    while db.scalar(select(User).where(User.username == username)) is not None:
        username = f"{base_username}{suffix}"
        suffix += 1

    user = User(
        username=username,
        email=email,
        password_hash=hash_password(payload.password),
        full_name=payload.full_name.strip(),
        role=payload.role,
        email_verified=True,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    firestore_sync.sync_document(
        "users",
        user.email,
        {
            "username": user.username,
            "email": user.email,
            "full_name": user.full_name,
            "role": user.role,
            "email_verified": user.email_verified,
        },
    )
    return AdminUserOut(
        id=user.id,
        username=user.username,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        email_verified=user.email_verified,
    )


@app.put("/api/admin/users/{user_id}", response_model=AdminUserOut)
def update_admin_user(
    user_id: int, payload: AdminUserUpdate, db: Session = Depends(get_db)
):
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Pengguna tidak ditemukan.",
        )
    if payload.full_name is not None:
        user.full_name = payload.full_name.strip()
    if payload.role is not None:
        user.role = payload.role
    if payload.email_verified is not None:
        user.email_verified = payload.email_verified
    db.commit()
    db.refresh(user)
    firestore_sync.sync_document(
        "users",
        user.firebase_uid or user.email,
        {
            "username": user.username,
            "email": user.email,
            "full_name": user.full_name,
            "role": user.role,
            "email_verified": user.email_verified,
        },
    )
    return AdminUserOut(
        id=user.id,
        username=user.username,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        email_verified=user.email_verified,
    )


@app.delete("/api/admin/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_admin_user(user_id: int, db: Session = Depends(get_db)):
    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Pengguna tidak ditemukan.",
        )
    if user.username == "admin":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Akun admin bawaan sistem tidak dapat dihapus.",
        )
    db.delete(user)
    db.commit()
    return None


@app.get("/api/admin/model-settings", response_model=ModelSettingOut)
def get_model_settings(db: Session = Depends(get_db)):
    setting = db.scalar(select(ModelSetting).limit(1))
    if setting is None:
        setting = ModelSetting()
        db.add(setting)
        db.commit()
        db.refresh(setting)
    return ModelSettingOut(
        n_estimators=setting.n_estimators,
        max_depth=setting.max_depth,
        high_risk_threshold=setting.high_risk_threshold,
        medium_risk_threshold=setting.medium_risk_threshold,
        overtime_warning_hours=setting.overtime_warning_hours,
        low_satisfaction_threshold=setting.low_satisfaction_threshold,
        updated_at=setting.updated_at,
    )


@app.put("/api/admin/model-settings", response_model=ModelSettingOut)
def update_model_settings(
    payload: ModelSettingUpdate, db: Session = Depends(get_db)
):
    if payload.medium_risk_threshold >= payload.high_risk_threshold:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Ambang risiko sedang harus lebih kecil dari ambang risiko tinggi.",
        )
    setting = db.scalar(select(ModelSetting).limit(1))
    if setting is None:
        setting = ModelSetting()
        db.add(setting)
    setting.n_estimators = payload.n_estimators
    setting.max_depth = payload.max_depth
    setting.high_risk_threshold = payload.high_risk_threshold
    setting.medium_risk_threshold = payload.medium_risk_threshold
    setting.overtime_warning_hours = payload.overtime_warning_hours
    setting.low_satisfaction_threshold = payload.low_satisfaction_threshold
    setting.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(setting)

    turnover_model.reconfigure(
        ModelConfig(
            n_estimators=setting.n_estimators,
            max_depth=setting.max_depth,
            high_risk_threshold=setting.high_risk_threshold,
            medium_risk_threshold=setting.medium_risk_threshold,
            overtime_warning_hours=setting.overtime_warning_hours,
            low_satisfaction_threshold=setting.low_satisfaction_threshold,
        )
    )
    firestore_sync.sync_document(
        "model_settings",
        "active",
        {
            "n_estimators": setting.n_estimators,
            "max_depth": setting.max_depth,
            "high_risk_threshold": setting.high_risk_threshold,
            "medium_risk_threshold": setting.medium_risk_threshold,
            "overtime_warning_hours": setting.overtime_warning_hours,
            "low_satisfaction_threshold": setting.low_satisfaction_threshold,
            "updated_at": setting.updated_at.isoformat(),
        },
    )
    return ModelSettingOut(
        n_estimators=setting.n_estimators,
        max_depth=setting.max_depth,
        high_risk_threshold=setting.high_risk_threshold,
        medium_risk_threshold=setting.medium_risk_threshold,
        overtime_warning_hours=setting.overtime_warning_hours,
        low_satisfaction_threshold=setting.low_satisfaction_threshold,
        updated_at=setting.updated_at,
    )
