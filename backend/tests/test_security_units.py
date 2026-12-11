import os

from app.core.config import get_settings
from app.core.rate_limit import SlidingWindowRateLimiter
from app.core.security import (
    create_access_token,
    decode_access_token,
    generate_otp_code,
    hash_password,
    hash_token,
    verify_password,
)
from tests.conftest import auth_headers, login_as


def test_argon2_hashing_and_jwt_tamper_protection():
    pw_hash = hash_password("Kprit@Secure99")
    assert pw_hash != "Kprit@Secure99"
    assert verify_password("Kprit@Secure99", pw_hash) is True
    assert verify_password("WrongPassword", pw_hash) is False

    otp = generate_otp_code(6)
    assert len(otp) == 6 and otp.isdigit()
    assert hash_token(otp) != otp

    token = create_access_token("user-123", "student", "sess-123")
    decoded = decode_access_token(token)
    assert decoded["sub"] == "user-123"
    assert decoded["role"] == "student"

    # Tampering signature must raise
    parts = token.split(".")
    tampered = f"{parts[0]}.{parts[1]}.invalid_signature"
    try:
        decode_access_token(tampered)
        assert False, "Tampered JWT should have failed"
    except Exception:
        pass


def test_sliding_window_rate_limiter_unit():
    limiter = SlidingWindowRateLimiter()
    for _ in range(3):
        allowed, _ = limiter.check("test:ip", limit=3, window_seconds=60)
        assert allowed is True
    allowed, retry = limiter.check("test:ip", limit=3, window_seconds=60)
    assert allowed is False
    assert retry >= 1


def test_external_roster_unconfigured_returns_503(client, monkeypatch):
    monkeypatch.setenv("ROSTER_VERIFICATION_MODE", "external_api")
    monkeypatch.setenv("INSTITUTIONAL_ROSTER_API_URL", "")
    monkeypatch.setenv("INSTITUTIONAL_ROSTER_API_KEY", "")
    get_settings.cache_clear()
    try:
        r = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Test Student",
                "email": "test.ext@gmail.com",
                "student_id": "22K91A0599",
                "department": "CSE",
                "password": "StrongPassword@1",
            },
        )
        assert r.status_code == 503
        assert "not configured" in r.json()["detail"].lower()
    finally:
        monkeypatch.setenv("ROSTER_VERIFICATION_MODE", "database")
        get_settings.cache_clear()


def test_saved_events_and_saved_announcements_filters(client):
    student = login_as(client, "22K91A0542", "Student@123")
    h = auth_headers(student["tokens"]["access_token"])

    saved_ev = client.get("/api/v1/events?saved_only=true", headers=h)
    assert saved_ev.status_code == 200
    assert len(saved_ev.json()) >= 1
    assert all(e["is_saved"] is True for e in saved_ev.json())

    saved_ann = client.get("/api/v1/announcements?saved_only=true", headers=h)
    assert saved_ann.status_code == 200
    assert len(saved_ann.json()) >= 1
    assert all(a["is_saved"] is True for a in saved_ann.json())


def test_production_config_guards_and_postgres_url_normalization():
    from app.core.config import Settings

    # Render-style postgres:// URL normalizes to postgresql+psycopg://
    s = Settings(
        APP_ENV="production",
        SECRET_KEY="A" * 48,
        DATABASE_URL="postgres://user:pass@host:5432/kprit_db",
        DEMO_SEED_ENABLED=True,
        DEBUG=True,
    )
    assert s.DATABASE_URL == "postgresql+psycopg://user:pass@host:5432/kprit_db"
    assert s.DEMO_SEED_ENABLED is False
    assert s.DEBUG is False

    # Dev default secret must be rejected in production
    try:
        Settings(APP_ENV="production", DATABASE_URL="postgresql://u:p@h:5432/d")
        assert False, "Expected production config to reject default SECRET_KEY"
    except ValueError:
        pass


def test_health_reports_connected_database(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["database"] == "connected"

