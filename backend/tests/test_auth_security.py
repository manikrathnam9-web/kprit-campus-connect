from tests.conftest import auth_headers, login_as


def test_health_and_integrations_status(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"

    integ = client.get("/api/v1/auth/integrations-status")
    assert integ.status_code == 200
    data = integ.json()
    assert data["roster_verification"]["mode"] == "database"
    assert data["email_provider"]["provider"] == "console"


def test_student_registration_personal_email_and_otp_verification(client):
    # Diya Reddy (22K91A0543) is in demo roster; register with personal gmail
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Diya Reddy",
            "email": "diya.personal@gmail.com",
            "student_id": "22k91a0543",
            "department": "CSE",
            "year_semester": "3rd Year, Sem VI",
            "password": "StrongPassword@2026",
        },
    )
    assert reg.status_code == 201, reg.text
    body = reg.json()
    assert body["user"]["role"] == "student"
    assert body["user"]["student_id"] == "22K91A0543"
    assert body["user"]["is_email_verified"] is False
    assert body["user"]["is_student_id_verified"] is True
    otp = body["dev_verification_otp"]
    assert len(otp) == 6

    # Login before email verification must be blocked with 403 EMAIL_NOT_VERIFIED
    unverified_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": "diya.personal@gmail.com", "password": "StrongPassword@2026"},
    )
    assert unverified_login.status_code == 403
    otp = unverified_login.json()["detail"]["dev_verification_otp"]

    # Verify via OTP
    verify = client.post(
        "/api/v1/auth/verify-email",
        json={"email": "diya.personal@gmail.com", "otp_code": otp},
    )
    assert verify.status_code == 200, verify.text
    v_data = verify.json()
    assert v_data["user"]["is_email_verified"] is True
    assert v_data["tokens"]["access_token"]
    assert v_data["tokens"]["refresh_token"]


def test_reject_unlisted_student_id(client):
    r = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Fake Student",
            "email": "fake@gmail.com",
            "student_id": "99Z99Z9999",
            "department": "CSE",
            "password": "StrongPassword@2026",
        },
    )
    assert r.status_code == 400
    assert "roster" in r.json()["detail"].lower()


def test_prevent_self_privilege_escalation_on_registration(client):
    for attempted_role in ["admin", "faculty"]:
        r = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Attacker",
                "email": f"attacker_{attempted_role}@kprit.ac.in",
                "student_id": "23K91A0601",
                "department": "AIML",
                "password": "StrongPassword@2026",
                "role": attempted_role,
            },
        )
        assert r.status_code == 403


def test_refresh_token_rotation_and_reuse_detection(client):
    auth = login_as(client, "22K91A0542", "Student@123")
    access1 = auth["tokens"]["access_token"]
    refresh1 = auth["tokens"]["refresh_token"]

    # Rotate once -> gets refresh2
    rot = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh1})
    assert rot.status_code == 200, rot.text
    refresh2 = rot.json()["refresh_token"]
    access2 = rot.json()["access_token"]
    assert refresh2 != refresh1

    # Replay old refresh1 -> MUST trigger family revocation (401)
    replay = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh1})
    assert replay.status_code == 401
    assert "reuse detected" in replay.json()["detail"].lower()

    # Now refresh2 and access2 must ALSO be revoked!
    after_breach = client.post("/api/v1/auth/refresh", json={"refresh_token": refresh2})
    assert after_breach.status_code == 401
    me_after = client.get("/api/v1/users/me", headers=auth_headers(access2))
    assert me_after.status_code == 401
    me_first = client.get("/api/v1/users/me", headers=auth_headers(access1))
    assert me_first.status_code == 401


def test_password_reset_flow(client):
    # Register Rohan Verma (23K91A0601) and verify via link
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Rohan Verma",
            "email": "rohan.verma@kprit.ac.in",
            "student_id": "23K91A0601",
            "department": "AIML",
            "password": "OldPassword@123",
        },
    )
    assert reg.status_code == 201
    link = reg.json()["dev_verification_link"]
    token = link.split("token=")[-1]
    v = client.get(f"/api/v1/auth/verify-email-link?token={token}")
    assert v.status_code == 200
    assert v.json()["verified"] is True

    # Request password reset
    fp = client.post("/api/v1/auth/forgot-password", json={"email": "rohan.verma@kprit.ac.in"})
    assert fp.status_code == 200
    reset_otp = fp.json()["dev_reset_otp"]

    # Complete reset
    rp = client.post(
        "/api/v1/auth/reset-password",
        json={
            "email": "rohan.verma@kprit.ac.in",
            "otp_or_token": reset_otp,
            "new_password": "NewPassword@456",
        },
    )
    assert rp.status_code == 200

    # Old password fails, new password succeeds
    old_try = client.post(
        "/api/v1/auth/login",
        json={"identifier": "rohan.verma@kprit.ac.in", "password": "OldPassword@123"},
    )
    assert old_try.status_code == 401
    new_try = login_as(client, "rohan.verma@kprit.ac.in", "NewPassword@456")
    assert new_try["user"]["student_id"] == "23K91A0601"


def test_account_lockout_after_repeated_failures(client):
    # Use Ananya roster entry to isolate lockout test
    client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Ananya Rao",
            "email": "ananya.lock@kprit.ac.in",
            "student_id": "24K91A0412",
            "department": "ECE",
            "password": "CorrectPassword@1",
        },
    )
    for _ in range(5):
        r = client.post(
            "/api/v1/auth/login",
            json={"identifier": "ananya.lock@kprit.ac.in", "password": "WrongPassword!"},
        )
        assert r.status_code == 401

    locked = client.post(
        "/api/v1/auth/login",
        json={"identifier": "ananya.lock@kprit.ac.in", "password": "CorrectPassword@1"},
    )
    assert locked.status_code == 423


def test_session_listing_and_logout(client):
    auth = login_as(client, "22K91A0542", "Student@123")
    token = auth["tokens"]["access_token"]
    sessions = client.get("/api/v1/auth/sessions", headers=auth_headers(token))
    assert sessions.status_code == 200
    assert any(s["is_current"] for s in sessions.json())

    out = client.post(
        "/api/v1/auth/logout",
        json={"refresh_token": auth["tokens"]["refresh_token"]},
        headers=auth_headers(token),
    )
    assert out.status_code == 200
    # Access token tied to logged out session must now be rejected
    me = client.get("/api/v1/users/me", headers=auth_headers(token))
    assert me.status_code == 401
