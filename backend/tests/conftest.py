import os
import tempfile

# Force isolated test SQLite database before importing app modules
_TEST_DB_FILE = os.path.join(tempfile.gettempdir(), "kprit_campus_test.db")
if os.path.exists(_TEST_DB_FILE):
    os.remove(_TEST_DB_FILE)

os.environ["APP_ENV"] = "development"
os.environ["DATABASE_URL"] = f"sqlite:///{_TEST_DB_FILE}"
os.environ["DEMO_SEED_ENABLED"] = "true"
os.environ["EMAIL_PROVIDER"] = "console"
os.environ["ROSTER_VERIFICATION_MODE"] = "database"
os.environ["AUTH_RATE_LIMIT_PER_MINUTE"] = "200"
os.environ["RATE_LIMIT_REQUESTS_PER_MINUTE"] = "1000"

from fastapi.testclient import TestClient
import pytest

from app.core.rate_limit import rate_limiter
from app.db.base import Base
from app.db.seed import seed_demo_data
from app.db.session import SessionLocal, engine
from app.main import app


@pytest.fixture(scope="session", autouse=True)
def setup_test_db():
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        seed_demo_data(db)
    finally:
        db.close()
    yield
    Base.metadata.drop_all(bind=engine)
    engine.dispose()
    if os.path.exists(_TEST_DB_FILE):
        try:
            os.remove(_TEST_DB_FILE)
        except OSError:
            pass


@pytest.fixture(autouse=True)
def reset_rate_limits():
    rate_limiter.reset()


@pytest.fixture()
def client():
    with TestClient(app) as c:
        yield c


@pytest.fixture()
def db_session():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def login_as(client: TestClient, identifier: str, password: str) -> dict:
    resp = client.post(
        "/api/v1/auth/login",
        json={"identifier": identifier, "password": password, "device_info": "pytest"},
    )
    assert resp.status_code == 200, resp.text
    return resp.json()


def auth_headers(token: str) -> dict:
    return {"Authorization": f"Bearer {token}"}
