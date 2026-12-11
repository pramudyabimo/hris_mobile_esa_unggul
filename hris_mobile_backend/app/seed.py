import hashlib
import json

from sqlalchemy import select
from sqlalchemy.orm import Session

from .ml.turnover_model import turnover_model
from .models import (
    Employee,
    NotificationLog,
    RetentionFollowUp,
    TurnoverPrediction,
    User,
)
from .services.firestore_sync import firestore_sync


def hash_password(raw: str) -> str:
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def format_tenure_label(months: int) -> str:
    years = months // 12
    rem_months = months % 12
    if years == 0:
        return f"{rem_months} bulan"
    if rem_months == 0:
        return f"{years} tahun"
    return f"{years} tahun {rem_months} bulan"


def seed_initial_data(db: Session) -> None:
    if db.scalar(select(User.id).limit(1)) is None:
        users = [
            User(
                username="admin",
                email="admin@hris.local",
                password_hash=hash_password("admin123"),
                full_name="Admin Sistem",
                role="Admin Sistem",
                email_verified=True,
            ),
            User(
                username="staf.hr",
                email="hr@hris.local",
                password_hash=hash_password("hr123"),
                full_name="Staf HR",
                role="Staf HR",
                email_verified=True,
            ),
            User(
                username="manajer.hr",
                email="manajer@hris.local",
                password_hash=hash_password("manajer123"),
                full_name="Manajer HR",
                role="Manajer HR",
                email_verified=True,
            ),
        ]
        db.add_all(users)
        db.commit()

    if db.scalar(select(Employee.id).limit(1)) is None:
        raw_employees = [
            ("EMP-024", "Andi Pratama", "Operasional", "Staff Operasional", 27, 34, 2.1, False),
            ("EMP-018", "Siti Rahma", "Keuangan", "Financial Analyst", 49, 6, 4.3, True),
            ("EMP-031", "Budi Santoso", "IT", "Junior Developer", 20, 22, 3.1, False),
            ("EMP-006", "Dewi Anggraini", "HR", "HR Officer", 62, 4, 4.6, True),
            ("EMP-015", "Rizky Firmansyah", "Operasional", "Team Leader", 41, 30, 2.4, False),
            ("EMP-042", "Nadia Putri", "Pemasaran", "Digital Marketing", 15, 26, 2.9, False),
            ("EMP-050", "Fajar Nugroho", "IT", "System Analyst", 54, 8, 4.2, True),
            ("EMP-057", "Lestari Wulandari", "Keuangan", "Tax Specialist", 33, 18, 3.4, False),
            ("EMP-063", "Hendra Wijaya", "Operasional", "Warehouse Supervisor", 19, 32, 2.3, False),
            ("EMP-071", "Rina Kartika", "HR", "Recruitment Specialist", 44, 7, 4.4, True),
        ]

        created_employees: list[Employee] = []
        for (
            code,
            name,
            dept,
            position,
            tenure_months,
            overtime,
            satisfaction,
            promoted,
        ) in raw_employees:
            tenure_label = format_tenure_label(tenure_months)
            emp = Employee(
                employee_code=code,
                name=name,
                dept=dept,
                position=position,
                tenure_months=tenure_months,
                tenure_label=tenure_label,
                overtime_hours=overtime,
                satisfaction_score=satisfaction,
                promotion_last_2yrs=promoted,
            )
            db.add(emp)
            db.flush()

            pred_res = turnover_model.predict(
                tenure_months=tenure_months,
                overtime_hours=overtime,
                satisfaction_score=satisfaction,
                promotion_last_2yrs=promoted,
            )
            prediction = TurnoverPrediction(
                employee_id=emp.id,
                risk_score=pred_res.risk_score,
                risk_label=pred_res.risk_label,
                factors_json=json.dumps(pred_res.factors, ensure_ascii=False),
            )
            db.add(prediction)
            created_employees.append(emp)

            firestore_sync.sync_document(
                "employees",
                code,
                {
                    "employee_code": code,
                    "name": name,
                    "dept": dept,
                    "position": position,
                    "tenure_months": tenure_months,
                    "tenure_label": tenure_label,
                    "overtime_hours": overtime,
                    "satisfaction_score": satisfaction,
                    "promotion_last_2yrs": promoted,
                    "risk_score": pred_res.risk_score,
                    "risk_label": pred_res.risk_label,
                },
            )
            firestore_sync.sync_document(
                "turnover_predictions",
                code,
                {
                    "employee_code": code,
                    "name": name,
                    "dept": dept,
                    "risk_score": pred_res.risk_score,
                    "risk_label": pred_res.risk_label,
                    "factors": pred_res.factors,
                },
            )

        db.flush()

        # Tambah contoh tindak lanjut awal untuk karyawan risiko tinggi pertama
        first_emp = created_employees[0]
        follow_up = RetentionFollowUp(
            employee_id=first_emp.id,
            action_type="Wawancara retensi",
            responsible="Manajer HR",
            follow_up_date="24 November 2026",
            notes="Evaluasi beban jam lembur operasional.",
            status="Terjadwal",
        )
        db.add(follow_up)
        db.flush()

        firestore_sync.sync_document(
            "retention_follow_ups",
            str(follow_up.id),
            {
                "id": follow_up.id,
                "employee_code": first_emp.employee_code,
                "employee_name": first_emp.name,
                "action_type": follow_up.action_type,
                "responsible": follow_up.responsible,
                "follow_up_date": follow_up.follow_up_date,
                "notes": follow_up.notes,
                "status": follow_up.status,
            },
        )

        # Tambah log notifikasi awal
        notif = NotificationLog(
            title="Peringatan Risiko Turnover Tinggi",
            body=f"{first_emp.name} ({first_emp.employee_code}) terdeteksi berisiko tinggi dan telah dijadwalkan wawancara retensi.",
            category="high_risk",
            employee_code=first_emp.employee_code,
            is_read=False,
        )
        db.add(notif)
        db.flush()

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
            },
        )
        db.commit()
