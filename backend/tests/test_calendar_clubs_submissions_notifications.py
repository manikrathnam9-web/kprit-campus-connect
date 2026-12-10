from datetime import datetime, timedelta, timezone

from tests.conftest import auth_headers, login_as


def test_calendar_clubs_submissions_notifications_and_profile(client):
    student = login_as(client, "22K91A0542", "Student@123")
    s_h = auth_headers(student["tokens"]["access_token"])
    faculty = login_as(client, "faculty@kprit.ac.in", "Faculty@123")
    f_h = auth_headers(faculty["tokens"]["access_token"])
    admin = login_as(client, "admin@kprit.ac.in", "Admin@123")
    a_h = auth_headers(admin["tokens"]["access_token"])

    # 1. Profile & Preferences
    me = client.get("/api/v1/users/me", headers=s_h)
    assert me.status_code == 200
    assert me.json()["student_id"] == "22K91A0542"

    upd = client.patch("/api/v1/users/me", json={"bio": "Updated CSE student bio"}, headers=s_h)
    assert upd.status_code == 200
    assert upd.json()["bio"] == "Updated CSE student bio"

    pref = client.put(
        "/api/v1/users/me/preferences",
        json={
            "exam_alerts": True,
            "event_reminders": False,
            "placement_updates": True,
            "club_updates": True,
            "push_enabled": True,
            "email_digest": True,
        },
        headers=s_h,
    )
    assert pref.status_code == 200
    assert pref.json()["event_reminders"] is False

    # 2. Calendar
    cal = client.get("/api/v1/calendar", headers=s_h)
    assert cal.status_code == 200
    assert len(cal.json()) >= 4

    new_cal = client.post(
        "/api/v1/calendar",
        json={
            "title": "Annual Convocation Day",
            "entry_type": "academic",
            "start_at": (datetime.now(timezone.utc) + timedelta(days=30)).isoformat(),
            "is_all_day": True,
            "location": "Main Auditorium",
        },
        headers=f_h,
    )
    assert new_cal.status_code == 201

    # 3. Clubs & Categories
    clubs = client.get("/api/v1/clubs", headers=s_h)
    assert clubs.status_code == 200
    club_id = clubs.json()[2]["id"]
    toggle_club = client.post(f"/api/v1/clubs/{club_id}/membership", headers=s_h)
    assert toggle_club.status_code == 200

    cat = client.post(
        "/api/v1/categories",
        json={"name": "Entrepreneurship", "scope": "event", "color_hex": "#B84D00"},
        headers=a_h,
    )
    assert cat.status_code == 201

    # 4. Student Submissions -> Faculty Approval -> Student Notification
    sub = client.post(
        "/api/v1/submissions",
        json={
            "title": "KPRIT CyberSecurity CTF",
            "submission_type": "event_proposal",
            "category": "Technical",
            "description": "4-hour capture the flag security competition for all departments.",
            "proposed_venue": "CSE Seminar Hall",
        },
        headers=s_h,
    )
    assert sub.status_code == 201
    sub_id = sub.json()["id"]

    # Student cannot review own submission
    assert (
        client.post(
            f"/api/v1/submissions/{sub_id}/review",
            json={"status": "approved"},
            headers=s_h,
        ).status_code
        == 403
    )

    rev = client.post(
        f"/api/v1/submissions/{sub_id}/review",
        json={"status": "approved", "review_comment": "Great initiative! Approved for next month."},
        headers=f_h,
    )
    assert rev.status_code == 200
    assert rev.json()["status"] == "approved"

    # 5. Notifications & Broadcast
    bc = client.post(
        "/api/v1/notifications/broadcast",
        json={
            "title": "Campus Wi-Fi Maintenance",
            "body": "Wi-Fi maintenance scheduled on Sunday 2 AM to 4 AM.",
            "category": "system",
            "priority": "important",
            "target_role": "student",
            "send_push": True,
        },
        headers=a_h,
    )
    assert bc.status_code == 200
    assert bc.json()["recipients"] >= 1

    notifs = client.get("/api/v1/notifications", headers=s_h)
    assert notifs.status_code == 200
    assert notifs.json()["unread_count"] >= 1

    first_id = notifs.json()["items"][0]["id"]
    assert client.post(f"/api/v1/notifications/{first_id}/read", headers=s_h).status_code == 200
    assert client.post("/api/v1/notifications/read-all", headers=s_h).status_code == 200
