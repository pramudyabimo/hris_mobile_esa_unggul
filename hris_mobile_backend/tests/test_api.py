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

        # 3. Dashboard & Employees
        dash = client.get("/api/dashboard")
        assert dash.status_code == 200
        assert dash.json()["total_employees"] >= 5

        search = client.get("/api/employees?q=Andi")
        assert search.status_code == 200
        items = search.json()
        assert len(items) == 1
        assert items[0]["id"] == "EMP-024"

        # 4. Random Forest recalculate
        recalc = client.post("/api/predictions/EMP-024/recalculate")
        assert recalc.status_code == 200
        assert recalc.json()["risk_label"] in ("Rendah", "Sedang", "Tinggi")

        # 5. Create follow-up & verify count increases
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
        assert created.json()["employee_code"] == "EMP-024"

        after_count = client.get("/api/dashboard").json()["follow_up_count"]
        assert after_count == before_count + 1
