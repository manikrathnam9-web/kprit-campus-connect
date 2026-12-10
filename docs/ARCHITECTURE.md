# KPRIT Campus Connect — System Architecture

## 1. Overview
KPRIT Campus Connect is a multi-platform university portal serving **Students**, **Faculty**, and **Campus Administrators** across **Android**, **iOS**, and **Web** from a single Flutter codebase backed by a Python FastAPI service and SQLAlchemy ORM.

```
Flutter Client (Android / iOS / Web)
   ├── Riverpod State Management + GoRouter (animated transitions + RBAC guards)
   ├── ApiClient (JWT Bearer + automatic refresh-token rotation on 401)
   └── KPRIT Design System (Navy #0F2647, Royal Blue #1D4ED8, Orange #B84D00/#F97316, Poppins/Inter/Spline Sans Mono)
          │
          ▼ HTTPS / REST (/api/v1)
FastAPI Backend
   ├── Core Security: Argon2id hashing, HS256 JWT access tokens, SHA-256 hashed refresh token families
   ├── Abuse Protection: Sliding-window rate limiter + 5-attempt account lockout
   ├── Resource-level RBAC: Student / Faculty / Admin dependencies + privilege-escalation prevention
   ├── Pluggable Integrations:
   │      ├── RosterVerificationService (Database Roster or Institutional HTTP API)
   │      ├── EmailService (Console Dev / SMTP / SendGrid)
   │      └── FCMService (Firebase Admin SDK Multicast Push)
   └── AuditLogger: Immutable audit_logs table for auth, moderation, roster & admin changes
          │
          ▼ SQLAlchemy 2.0 + Alembic Migrations
Database
   ├── Local Development: SQLite (kprit_campus.db)
   └── Production: PostgreSQL 16+ (psycopg v3)
```

## 2. Database Schema
- `users`: Identity, role (`student`, `faculty`, `admin`), verified flags (`is_email_verified`, `is_student_id_verified`), lockout counters.
- `refresh_tokens`: Session records with `family_id`, `replaced_by_id`, `revoked_at` for token rotation and replay detection.
- `verification_tokens`: 6-digit OTP + signed link hashes for email verification and password reset.
- `institutional_roster_entries`: Authorized Student IDs (`is_demo` flag separates dev entries from official imported records).
- `events`, `event_registrations`, `saved_events`: Campus events, unique pass codes (`#KPR-XXXX`), capacity tracking, bookmarks.
- `announcements`, `saved_announcements`: Priority notices (`urgent`, `important`, `general`), moderation status (`approved`, `pending`, `rejected`), bookmarks.
- `calendar_entries`: Academic events, exams, placements, and holidays.
- `clubs`, `club_memberships`, `categories`: Campus societies and configurable categories.
- `student_submissions`: Student event/club/achievement proposals reviewed by Faculty or Admin.
- `notifications`, `notification_preferences`, `device_tokens`: Notification inbox, user alert preferences, and FCM device registration tokens.
- `audit_logs`, `system_settings`: Administrative audit trail and runtime configuration.
