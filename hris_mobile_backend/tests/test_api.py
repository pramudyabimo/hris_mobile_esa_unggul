import uuid

from fastapi.testclient import TestClient

from app.main import app


def test_health_and_auth_and_flows():
    with TestClient(app) as client:
        # 1. Health check
        health = client.get("/health")
        assert health.status_code == 200
        assert health.json()["status"] == "ok"

        # 2. Login gagal & berhasil
        bad_login = client.post(
            "/api/auth/login",
            json={"identifier": "hr@hris.local", "password": "salah"},
        )
        assert bad_login.status_code == 401

        good_login = client.post(
            "/api/auth/login",
            json={"identifier": "hr@hris.local", "password": "hr123"},
        )
        assert good_login.status_code == 200
        assert good_login.json()["role"] == "Staf HR"

        # 3. Register & Firebase User Sync
        unique_suffix = uuid.uuid4().hex[:6]
        reg = client.post(
            "/api/auth/register",
            json={
                "full_name": "Budi HR Baru",
                "email": f"budi.{unique_suffix}@hris.local",
                "password": "password123",
                "role": "Staf HR",
                "email_verified": False,
            },
        )
        assert reg.status_code == 201
        assert reg.json()["email"] == f"budi.{unique_suffix}@hris.local"

        synced = client.post(
            "/api/auth/firebase-sync",
            json={
                "uid": f"fb-uid-{unique_suffix}",
                "email": f"google.{unique_suffix}@gmail.com",
                "full_name": "Google HR User",
                "role": "Manajer HR",
                "email_verified": True,
            },
        )
        assert synced.status_code == 200
        assert synced.json()["uid"] == f"fb-uid-{unique_suffix}"
        assert synced.json()["email_verified"] is True

        # 4. Dashboard & Employees CRUD
        dash = client.get("/api/dashboard")
        assert dash.status_code == 200
        assert dash.json()["total_employees"] >= 5

        search = client.get("/api/employees?q=Andi")
        assert search.status_code == 200
        items = search.json()
        assert len(items) == 1
        assert items[0]["id"] == "EMP-024"

        new_code = f"EMP-T{unique_suffix[:3].upper()}"
        created_emp = client.post(
            "/api/employees",
            json={
                "employee_code": new_code,
                "name": "Karyawan Uji Turnover",
                "dept": "Operasional",
                "position": "Staff Shift",
                "tenure_months": 14,
                "overtime_hours": 36,
                "satisfaction_score": 2.0,
                "promotion_last_2yrs": False,
            },
        )
        assert created_emp.status_code == 201
        assert created_emp.json()["id"] == new_code
        assert created_emp.json()["risk_label"] in ("Rendah", "Sedang", "Tinggi")

        updated_emp = client.put(
            f"/api/employees/{new_code}",
            json={
                "overtime_hours": 6,
                "satisfaction_score": 4.5,
                "promotion_last_2yrs": True,
            },
        )
        assert updated_emp.status_code == 200
        assert updated_emp.json()["overtime_hours"] == 6

        # 5. Random Forest recalculate
        recalc = client.post("/api/predictions/EMP-024/recalculate")
        assert recalc.status_code == 200
        assert recalc.json()["risk_label"] in ("Rendah", "Sedang", "Tinggi")

        # 6. Follow-up create, status update & delete
        before_count = client.get("/api/dashboard").json()["follow_up_count"]
        created = client.post(
            "/api/follow-ups",
            json={
                "employee_code": "EMP-024",
                "action_type": "Wawancara retensi",
                "responsible": "HR Manager",
                "follow_up_date": "25 November 2026",
                "notes": "Diskusi penjadwalan shift",
            },
        )
        assert created.status_code == 201
        follow_up_id = created.json()["id"]
        assert created.json()["employee_code"] == "EMP-024"

        after_count = client.get("/api/dashboard").json()["follow_up_count"]
        assert after_count == before_count + 1

        patched = client.patch(
            f"/api/follow-ups/{follow_up_id}/status",
            json={"status": "Selesai"},
        )
        assert patched.status_code == 200
        assert patched.json()["status"] == "Selesai"

        deleted_fu = client.delete(f"/api/follow-ups/{follow_up_id}")
        assert deleted_fu.status_code == 204

        # 7. Notifications & FCM token registration
        reg_token = client.post(
            "/api/notifications/register-token",
            json={
                "user_email": "hr@hris.local",
                "fcm_token": f"fake-fcm-token-{unique_suffix}-1234567890",
                "platform": "android",
            },
        )
        assert reg_token.status_code == 201

        sent_notif = client.post(
            "/api/notifications/send",
            json={
                "title": "Uji Notifikasi HRIS",
                "body": "Pengujian notifikasi FCM backend.",
                "category": "info",
            },
        )
        assert sent_notif.status_code == 201
        notif_id = sent_notif.json()["id"]

        marked = client.patch(f"/api/notifications/{notif_id}/read")
        assert marked.status_code == 200
        assert marked.json()["is_read"] is True

        # Clean up test employee
        deleted_emp = client.delete(f"/api/employees/{new_code}")
        assert deleted_emp.status_code == 204
