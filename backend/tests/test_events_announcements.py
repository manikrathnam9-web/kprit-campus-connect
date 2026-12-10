from datetime import datetime, timedelta, timezone

from tests.conftest import auth_headers, login_as


def test_student_events_search_filter_save_and_register(client):
    student = login_as(client, "22K91A0542", "Student@123")
    headers = auth_headers(student["tokens"]["access_token"])

    # List & filter events
    all_ev = client.get("/api/v1/events", headers=headers)
    assert all_ev.status_code == 200
    events = all_ev.json()
    assert len(events) >= 5

    hackathons = client.get("/api/v1/events?category=Hackathons", headers=headers)
    assert hackathons.status_code == 200
    assert all(e["category"] == "Hackathons" for e in hackathons.json())

    # Register for Hackathon event
    hackathon_id = hackathons.json()[0]["id"]
    reg = client.post(f"/api/v1/events/{hackathon_id}/register", headers=headers)
    assert reg.status_code == 201
    pass_code = reg.json()["pass_code"]
    assert pass_code.startswith("KPR-")

    # Toggle save event
    save1 = client.post(f"/api/v1/events/{hackathon_id}/save", headers=headers)
    assert save1.status_code == 200
    assert "saved" in save1.json()

    # Cancel registration
    cancel = client.delete(f"/api/v1/events/{hackathon_id}/register", headers=headers)
    assert cancel.status_code == 200


def test_faculty_create_event_and_student_forbidden(client):
    student = login_as(client, "22K91A0542", "Student@123")
    s_headers = auth_headers(student["tokens"]["access_token"])

    now = datetime.now(timezone.utc)
    payload = {
        "title": "Cloud Native Kubernetes Lab",
        "description": "Hands-on container orchestration workshop for KPRIT students.",
        "category": "Workshops",
        "venue": "Lab 4, CSE Block",
        "organizer_name": "Dept. of CSE",
        "start_at": (now + timedelta(days=5)).isoformat(),
        "end_at": (now + timedelta(days=5, hours=3)).isoformat(),
        "max_seats": 80,
    }

    # Student must be blocked from creating events
    denied = client.post("/api/v1/events", json=payload, headers=s_headers)
    assert denied.status_code == 403

    # Faculty creates event
    faculty = login_as(client, "faculty@kprit.ac.in", "Faculty@123")
    f_headers = auth_headers(faculty["tokens"]["access_token"])
    created = client.post("/api/v1/events", json=payload, headers=f_headers)
    assert created.status_code == 201
    ev_id = created.json()["id"]

    # Attendees endpoint accessible to faculty, forbidden to student
    assert client.get(f"/api/v1/events/{ev_id}/registrations", headers=s_headers).status_code == 403
    assert client.get(f"/api/v1/events/{ev_id}/registrations", headers=f_headers).status_code == 200


def test_announcements_publish_save_and_admin_moderate(client):
    faculty = login_as(client, "faculty@kprit.ac.in", "Faculty@123")
    f_headers = auth_headers(faculty["tokens"]["access_token"])
    admin = login_as(client, "admin@kprit.ac.in", "Admin@123")
    a_headers = auth_headers(admin["tokens"]["access_token"])
    student = login_as(client, "22K91A0542", "Student@123")
    s_headers = auth_headers(student["tokens"]["access_token"])

    # Faculty publishes an urgent notice
    pub = client.post(
        "/api/v1/announcements",
        json={
            "title": "DBMS Lab Viva Rescheduled",
            "content": "Sem VI DBMS external lab viva is moved to 12 Jan 2027 at 09:30 AM.",
            "topic": "Exams",
            "priority": "urgent",
            "issuer_name": "Dept. of CSE",
            "is_pinned": False,
        },
        headers=f_headers,
    )
    assert pub.status_code == 201
    ann_id = pub.json()["id"]

    # Student can see and save it
    listed = client.get("/api/v1/announcements?topic=Exams", headers=s_headers)
    assert any(a["id"] == ann_id for a in listed.json())
    saved = client.post(f"/api/v1/announcements/{ann_id}/save", headers=s_headers)
    assert saved.status_code == 200 and saved.json()["saved"] is True

    # Student cannot moderate
    assert (
        client.post(
            f"/api/v1/announcements/{ann_id}/moderate",
            json={"moderation_status": "rejected", "moderation_note": "Test"},
            headers=s_headers,
        ).status_code
        == 403
    )

    # Admin moderates to rejected -> hidden from student
    mod = client.post(
        f"/api/v1/announcements/{ann_id}/moderate",
        json={"moderation_status": "rejected", "moderation_note": "Duplicate notice"},
        headers=a_headers,
    )
    assert mod.status_code == 200
    assert mod.json()["moderation_status"] == "rejected"

    after_mod = client.get("/api/v1/announcements?topic=Exams", headers=s_headers)
    assert all(a["id"] != ann_id for a in after_mod.json())
