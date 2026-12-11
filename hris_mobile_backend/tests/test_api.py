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


def test_admin_master_data_and_ml_endpoints():
    with TestClient(app) as client:
        suffix = uuid.uuid4().hex[:6].upper()

        # 1. Admin Overview
        overview = client.get("/api/admin/overview")
        assert overview.status_code == 200
        assert overview.json()["departments_count"] >= 5
        assert overview.json()["positions_count"] >= 5
        assert overview.json()["action_types_count"] >= 4

        # 2. Master Department CRUD
        created_dept = client.post(
            "/api/master/departments",
            json={
                "code": f"D{suffix[:4]}",
                "name": f"Divisi Uji {suffix}",
                "description": "Departemen pengujian otomatis",
            },
        )
        assert created_dept.status_code == 201
        dept_id = created_dept.json()["id"]

        updated_dept = client.put(
            f"/api/master/departments/{dept_id}",
            json={"description": "Deskripsi diperbarui"},
        )
        assert updated_dept.status_code == 200
        assert updated_dept.json()["description"] == "Deskripsi diperbarui"

        assert client.delete(f"/api/master/departments/{dept_id}").status_code == 204

        # 3. Master Position CRUD
        created_pos = client.post(
            "/api/master/positions",
            json={
                "name": f"Jabatan Uji {suffix}",
                "department_name": "IT",
                "level": "Senior",
            },
        )
        assert created_pos.status_code == 201
        pos_id = created_pos.json()["id"]
        assert client.delete(f"/api/master/positions/{pos_id}").status_code == 204

        # 4. Master Action Type CRUD
        created_act = client.post(
            "/api/master/action-types",
            json={
                "name": f"Tindakan Uji {suffix}",
                "description": "Uji tindakan retensi",
                "default_priority": "Tinggi",
            },
        )
        assert created_act.status_code == 201
        act_id = created_act.json()["id"]
        assert client.delete(f"/api/master/action-types/{act_id}").status_code == 204

        # 5. Admin User CRUD
        created_user = client.post(
            "/api/admin/users",
            json={
                "full_name": "Admin Uji",
                "email": f"uji.{suffix.lower()}@hris.local",
                "password": "password123",
                "role": "Manajer HR",
            },
        )
        assert created_user.status_code == 201
        user_id = created_user.json()["id"]

        updated_user = client.put(
            f"/api/admin/users/{user_id}",
            json={"role": "Staf HR"},
        )
        assert updated_user.status_code == 200
        assert updated_user.json()["role"] == "Staf HR"
        assert client.delete(f"/api/admin/users/{user_id}").status_code == 204

        # 6. Random Forest Model Info, Settings & Simulation
        info = client.get("/api/predictions/model-info")
        assert info.status_code == 200
        assert info.json()["accuracy"] > 50.0
        assert len(info.json()["feature_importances"]) == 4

        sim = client.post(
            "/api/predictions/simulate",
            json={
                "tenure_months": 12,
                "overtime_hours": 38,
                "satisfaction_score": 1.8,
                "promotion_last_2yrs": False,
            },
        )
        assert sim.status_code == 200
        assert sim.json()["risk_label"] == "Tinggi"
        assert len(sim.json()["recommendation"]) > 10

        recalc_all = client.post("/api/predictions/recalculate-all")
        assert recalc_all.status_code == 200
        assert recalc_all.json()["recalculated_count"] >= 5

        history = client.get("/api/predictions/EMP-024/history")
        assert history.status_code == 200
        assert len(history.json()) >= 1
