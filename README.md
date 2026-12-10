# KPRIT Campus Connect

Official cross-platform campus portal for **Kommuri Pratap Reddy Institute of Technology (KPRIT)** built with **Flutter** (Android, iOS, Web) and **Python FastAPI** + **SQLAlchemy** + **Alembic** (SQLite local dev / PostgreSQL production).

## Features by Role

### Student Portal
- **Secure Registration & Verification**: Accepts college (`@kprit.ac.in`) and personal emails, validates Student IDs against the authorized KPRIT roster, and verifies email via 6-digit OTP or verification link.
- **Role-Aware Dashboard**: Quick campus navigation, animated stats, featured activity hero card, upcoming events, latest notices, and instant search.
- **Events & Digital Passes**: Category filters (`Technical`, `Hackathons`, `Workshops`, `Cultural`, `Sports`, `Saved`), Hero transitions to Event Details, one-tap registration with `#KPR-XXXX` confirmation pass, cancellation, and bookmarks.
- **Announcements & Academic Calendar**: Priority-coded notices (`Urgent`, `Important`, `General`), expandable cards, bookmarks, interactive monthly calendar with color-coded event/placement/holiday/exam markers.
- **Clubs & Student Submissions**: Join/leave verified campus clubs (`IEEE`, `CODE`, `ROBO`, `CULT`) and submit event/club/achievement proposals with live review tracking.
- **Notification Center & Security**: Read/unread tracking, notification preferences, active session inspection & remote revocation, password reset, and logout.

### Faculty Portal
- **Faculty Engagement Studio**: Live counts of created events, total student registrations, and pending submission reviews.
- **Event & Calendar Management**: Create/edit events (auto-synced to Academic Calendar) and view registered student rosters.
- **Official Announcements & Submissions**: Publish urgent/important campus notices and approve/reject student proposals.

### Admin Console
- **User & Role Management**: Provision Faculty/Admin staff, manage roles (`student`, `faculty`, `admin`), and activate/deactivate accounts.
- **Student ID Roster Management**: Enroll and bulk-import authorized KPRIT student roll numbers.
- **Content Moderation & Broadcasts**: Approve/reject announcements, manage clubs & categories, and broadcast notifications (with FCM push support).
- **Audit Logs & System Settings**: Immutable security/admin audit trail and live integration status monitoring.

## Architecture & Tech Stack
- **Frontend**: Flutter 3.x, Riverpod, GoRouter, Google Fonts (`Poppins`, `Inter`, `Spline Sans Mono`), `flutter_secure_storage`, custom reduced-motion-aware animations.
- **Backend**: Python 3.13, FastAPI, SQLAlchemy 2.0, Alembic, Pydantic v2, Argon2id (`argon2-cffi`), PyJWT, sliding-window rate limiter, Firebase Admin SDK.
- **Database**: SQLite (local development) / PostgreSQL 16 (production).

## Local Installation

### 1. Backend Setup
```bash
cd backend
python -m venv .venv
# Windows:
.venv\Scripts\activate
# macOS/Linux:
# source .venv/bin/activate

pip install -r requirements.txt
copy .env.example .env   # cp .env.example .env on macOS/Linux
alembic upgrade head
uvicorn app.main:app --reload --port 8000
```
API docs are available at `http://localhost:8000/docs`.

### 2. Frontend Setup
```bash
cd frontend
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```
For Android Emulator, `AppConfig` automatically defaults to `http://10.0.2.2:8000/api/v1`.

## Running Tests
```bash
# Backend unit, auth, RBAC, and integration tests
cd backend
pytest -v

# Flutter widget, navigation, validation, and responsive UI tests
cd frontend
flutter test
```

## Documentation
- [Architecture](docs/ARCHITECTURE.md)
- [Deployment Guide](docs/DEPLOYMENT.md)
- [External Integrations & Credentials](docs/EXTERNAL_INTEGRATIONS.md)
- [Development Progress](docs/DEVELOPMENT_PROGRESS.md)
