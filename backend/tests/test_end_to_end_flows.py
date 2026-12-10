from datetime import datetime, timedelta, timezone

from tests.conftest import auth_headers, login_as


def test_event_update_delete_and_calendar_delete(client):
    faculty = login_as(client, "faculty@kprit.ac.in", "Faculty@123")
    f_h = auth_headers(faculty["tokens"]["access_token"])

    now = datetime.now(timezone.utc)
    ev = client.post(
        "/api/v1/events",
        json={
            "title": "Temporary Robotics Demo",
            "description": "Short robotics showcase in ECE courtyard.",
            "category": "Technical",
            "venue": "ECE Courtyard",
            "organizer_name": "ECE Robotics",
            "start_at": (now + timedelta(days=9)).isoformat(),
            "end_at": (now + timedelta(days=9, hours=2)).isoformat(),
            "max_seats": 50,
        },
        headers=f_h,
    )
    assert ev.status_code == 201
    ev_id = ev.json()["id"]

    upd = client.patch(
        f"/api/v1/events/{ev_id}",
        json={"venue": "ECE Auditorium", "max_seats": 75},
        headers=f_h,
    )
    assert upd.status_code == 200
    assert upd.json()["venue"] == "ECE Auditorium"
    assert upd.json()["max_seats"] == 75

    delete_ev = client.delete(f"/api/v1/events/{ev_id}", headers=f_h)
    assert delete_ev.status_code == 200

    # Calendar create & delete
    cal = client.post(
        "/api/v1/calendar",
        json={
            "title": "Temp Exam Review",
            "entry_type": "exam",
            "start_at": (now + timedelta(days=12)).isoformat(),
        },
        headers=f_h,
    )
    assert cal.status_code == 201
    cal_id = cal.json()["id"]
    assert client.delete(f"/api/v1/calendar/{cal_id}", headers=f_h).status_code == 200


def test_admin_user_status_deactivation_revokes_access(client):
    admin = login_as(client, "admin@kprit.ac.in", "Admin@123")
    a_h = auth_headers(admin["tokens"]["access_token"])

    # Register and verify Karthik Nair (24K91A1205)
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Karthik Nair",
            "email": "karthik.nair@kprit.ac.in",
            "student_id": "24K91A1205",
            "department": "IT",
            "password": "Karthik@Password1",
        },
    )
    assert reg.status_code == 201
    otp = reg.json()["dev_verification_otp"]
    ver = client.post(
        "/api/v1/auth/verify-email",
        json={"email": "karthik.nair@kprit.ac.in", "otp_code": otp},
    )
    assert ver.status_code == 200
    user_id = ver.json()["user"]["id"]
    k_h = auth_headers(ver.json()["tokens"]["access_token"])

    # Deactivate Karthik
    deact = client.patch(
        f"/api/v1/admin/users/{user_id}/status",
        json={"is_active": False, "reason": "Graduated"},
        headers=a_h,
    )
    assert deact.status_code == 200
    assert deact.json()["is_active"] is False

    # Existing token must immediately fail
    assert client.get("/api/v1/users/me", headers=k_h).status_code == 401
