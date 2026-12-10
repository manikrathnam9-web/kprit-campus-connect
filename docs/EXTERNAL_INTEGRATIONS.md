# External Integrations & Required Institutional Credentials

KPRIT Campus Connect never fabricates external connections or official student records. Below is the exact configuration required to activate each external integration in production:

## 1. KPRIT Student ID Roster / Institutional Identity Verification
- **Implemented in**: `backend/app/services/roster_service.py` & `POST /api/v1/admin/roster/import`
- **Option A — Official Institutional API**:
  Set:
  - `ROSTER_VERIFICATION_MODE=external_api`
  - `INSTITUTIONAL_ROSTER_API_URL=https://erp.kprit.ac.in/api/students/verify`
  - `INSTITUTIONAL_ROSTER_API_KEY=<bearer-token>`
  Expected JSON response: `{"verified": true, "active": true, "department": "CSE"}`.
- **Option B — Authorized Database Roster**:
  Set `ROSTER_VERIFICATION_MODE=database` and `DEMO_SEED_ENABLED=false`, then upload official KPRIT roll numbers via `POST /api/v1/admin/roster/import` or the **Admin Console → ID Roster** tab in the app.
- **Note**: In `development` mode with `DEMO_SEED_ENABLED=true`, 5 clearly flagged `is_demo=True` roster entries are seeded for local testing only.

## 2. Email Verification & Password Reset Delivery
- **Implemented in**: `backend/app/services/email_service.py`
- **SMTP Activation**:
  - `EMAIL_PROVIDER=smtp`
  - `EMAIL_FROM=noreply@kprit.ac.in`
  - `SMTP_HOST=smtp.gmail.com` (or institutional relay)
  - `SMTP_PORT=587`
  - `SMTP_USERNAME=<smtp-user>`
  - `SMTP_PASSWORD=<smtp-app-password>`
- **SendGrid Activation**:
  - `EMAIL_PROVIDER=sendgrid`
  - `SENDGRID_API_KEY=<api-key>`
- **Development Fallback**: `EMAIL_PROVIDER=console` logs OTP codes & verification links locally and surfaces them only in non-production responses.

## 3. Firebase Cloud Messaging (FCM Push Notifications)
- **Backend (`backend/app/services/fcm_service.py`)**:
  - Set `FIREBASE_CREDENTIALS_JSON` to the path or JSON content of your Firebase Service Account key.
- **Flutter Frontend (`frontend/lib/core/network/fcm_service.dart`)**:
  - Run `flutterfire configure` to generate `firebase_options.dart`, `android/app/google-services.json`, and `ios/Runner/GoogleService-Info.plist`.
  - Pass `--dart-define=FIREBASE_CONFIGURED=true` when building.
- **Current behavior without credentials**: In-app notifications are persisted in the database and delivered to the Notification Center; `/api/v1/admin/integrations-status` transparently reports `fcm.configured = false`.
