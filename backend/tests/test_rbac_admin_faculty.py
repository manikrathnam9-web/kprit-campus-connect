from tests.conftest import auth_headers, login_as


def test_rbac_admin_endpoints_blocked_for_student_and_faculty(client):
    student = login_as(client, "22K91A0542", "Student@123")
    faculty = login_as(client, "faculty@kprit.ac.in", "Faculty@123")
    admin = login_as(client, "admin@kprit.ac.in", "Admin@123")

    for actor in [student, faculty]:
        h = auth_headers(actor["tokens"]["access_token"])
        assert client.get("/api/v1/admin/dashboard", headers=h).status_code == 403
        assert client.get("/api/v1/admin/users", headers=h).status_code == 403
        assert client.get("/api/v1/admin/audit-logs", headers=h).status_code == 403

    a_h = auth_headers(admin["tokens"]["access_token"])
    dash = client.get("/api/v1/admin/dashboard", headers=a_h)
    assert dash.status_code == 200
    assert dash.json()["total_users"] >= 3

    logs = client.get("/api/v1/admin/audit-logs", headers=a_h)
    assert logs.status_code == 200
    assert len(logs.json()) >= 1


def test_admin_roster_import_and_staff_provisioning(client):
    admin = login_as(client, "admin@kprit.ac.in", "Admin@123")
    a_h = auth_headers(admin["tokens"]["access_token"])

    # Import new official roster entry
    imp = client.post(
        "/api/v1/admin/roster/import",
        json={
            "entries": [
                {
                    "student_id": "25K91A0501",
                    "full_name": "Siddharth Rao",
                    "department": "CSE",
                    "admission_year": 2025,
                    "official_email": "siddharth@kprit.ac.in",
                }
            ]
        },
        headers=a_h,
    )
    assert imp.status_code == 200
    assert imp.json()["added"] == 1

    # Provision new faculty user
    staff = client.post(
        "/api/v1/admin/users/staff",
        json={
            "full_name": "Prof. Sneha Iyer",
            "email": "sneha.iyer@kprit.ac.in",
            "employee_id": "KPRIT-FAC-209",
            "department": "AIML",
            "role": "faculty",
            "password": "FacultyPass@2026",
        },
        headers=a_h,
    )
    assert staff.status_code == 201
    assert staff.json()["role"] == "faculty"

    # Update system setting
    sett = client.put(
        "/api/v1/admin/settings/allow_personal_emails",
        json={"value": "true"},
        headers=a_h,
    )
    assert sett.status_code == 200


def test_faculty_dashboard_metrics(client):
    student = login_as(client, "22K91A0542", "Student@123")
    faculty = login_as(client, "faculty@kprit.ac.in", "Faculty@123")

    assert client.get("/api/v1/faculty/dashboard", headers=auth_headers(student["tokens"]["access_token"])).status_code == 403

    fd = client.get("/api/v1/faculty/dashboard", headers=auth_headers(faculty["tokens"]["access_token"]))
    assert fd.status_code == 200
    assert fd.json()["my_events_count"] >= 2
