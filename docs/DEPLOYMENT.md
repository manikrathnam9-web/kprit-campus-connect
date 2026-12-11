# Deployment Guide — KPRIT Campus Connect

## 1. Backend + PostgreSQL (Docker Compose)
1. Copy `backend/.env.example` to `.env` at the repository root or set environment variables directly:
   - `APP_ENV=production`
   - `DEMO_SEED_ENABLED=false`
   - `SECRET_KEY=<generate 64-byte random secret>`
   - `POSTGRES_PASSWORD=<strong database password>`
   - `CORS_ORIGINS=https://campus.kprit.ac.in`
2. Start PostgreSQL and FastAPI (automatically runs `alembic upgrade head`):
   ```bash
   docker compose up -d --build
   ```
3. Verify health:
   ```bash
   curl http://localhost:8000/health
   ```

## 2. Cloud PaaS (Render / Railway / Fly.io)
A ready-to-use `render.yaml` and `backend/Procfile` + `backend/Dockerfile` are included.
- Connect the GitHub repository on Render and choose **Blueprint** (`render.yaml`).
- Set `EMAIL_PROVIDER`, `SMTP_*` (or `SENDGRID_API_KEY`), `INSTITUTIONAL_ROSTER_API_*`, and `FIREBASE_CREDENTIALS_JSON` in the Render dashboard.

## 3. Database Migrations (Alembic)
```bash
cd backend
alembic upgrade head
# Create a new migration after model edits:
alembic revision --autogenerate -m "describe_change"
```

## 4. Flutter Web Build
```bash
cd frontend
flutter build web --release --dart-define=API_BASE_URL=https://api.your-domain.com/api/v1
```
Serve `frontend/build/web` from Nginx, Cloudflare Pages, Vercel, or Firebase Hosting.

## 5. Android Release Build & Signing
1. **Generate Release Keystore (one-time, keep outside Git)**:
   ```bash
   keytool -genkey -v -keystore ~/kprit-upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias kprit-upload
   ```
2. Create `frontend/android/key.properties` (already in `.gitignore`; **never commit**):
   ```properties
   storePassword=<keystore-password>
   keyPassword=<key-password>
   keyAlias=kprit-upload
   storeFile=/absolute/path/to/kprit-upload-keystore.jks
   ```
3. Add `android/app/google-services.json` from Firebase Console if enabling FCM.
4. Build APK or App Bundle:
   ```bash
   cd frontend
   flutter build apk --release --dart-define=API_BASE_URL=https://api.your-domain.com/api/v1
   flutter build appbundle --release --dart-define=API_BASE_URL=https://api.your-domain.com/api/v1
   ```
   Output APK path: `frontend/build/app/outputs/flutter-apk/app-release.apk`.
5. **Troubleshooting Android NDK `[CXX1101]`**:
   If Gradle fails with `[CXX1101] NDK at .../Sdk/ndk/28.2.13676358 did not have a source.properties file` (caused by an interrupted NDK download):
   - Delete the incomplete folder `.../Android/Sdk/ndk/28.2.13676358`.
   - Install **Android SDK Command-line Tools (`cmdline-tools/latest`)** and **NDK (Side by side) `28.2.13676358`** via Android Studio **SDK Manager → SDK Tools** (or `sdkmanager "ndk;28.2.13676358"`), accept licenses (`flutter doctor --android-licenses`), then re-run `flutter build apk --release`.

## 6. iOS Release Configuration (Requires macOS + Xcode)
iOS `.ipa` compilation cannot be executed on Windows and requires a macOS host with Xcode 15+, CocoaPods, and an Apple Developer Team provisioning profile:
1. Run `flutterfire configure` or add `ios/Runner/GoogleService-Info.plist` for FCM push notifications.
2. Enable **Push Notifications** and **Background Modes (Remote notifications)** capabilities in Xcode (`ios/Runner.xcworkspace`).
3. Build release archive on macOS:
   ```bash
   cd frontend
   flutter build ipa --release --dart-define=API_BASE_URL=https://api.your-domain.com/api/v1
   ```
