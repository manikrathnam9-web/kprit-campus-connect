import json
import logging
import os
from typing import List, Optional

from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.notification import DeviceToken

logger = logging.getLogger("kprit.fcm")


class FCMService:
    """Firebase Cloud Messaging service using firebase-admin when credentials are configured."""

    def __init__(self) -> None:
        self._app = None
        self._init_attempted = False

    def _ensure_initialized(self) -> bool:
        if self._app is not None:
            return True
        if self._init_attempted:
            return False
        self._init_attempted = True

        settings = get_settings()
        raw_creds = settings.FIREBASE_CREDENTIALS_JSON.strip()
        if not raw_creds:
            return False

        try:
            import firebase_admin
            from firebase_admin import credentials

            if os.path.isfile(raw_creds):
                cred = credentials.Certificate(raw_creds)
            else:
                cred = credentials.Certificate(json.loads(raw_creds))
            self._app = firebase_admin.initialize_app(cred)
            return True
        except Exception:
            logger.exception("Failed to initialize Firebase Admin SDK")
            return False

    def integration_status(self) -> dict:
        settings = get_settings()
        configured = bool(settings.FIREBASE_CREDENTIALS_JSON.strip())
        return {
            "provider": "firebase_cloud_messaging",
            "configured": configured,
            "missing_env": [] if configured else ["FIREBASE_CREDENTIALS_JSON"],
            "note": (
                "FCM active."
                if configured
                else "In-app notifications are persisted in DB; provide FIREBASE_CREDENTIALS_JSON to enable live FCM push."
            ),
        }

    def send_push_to_users(
        self,
        db: Session,
        user_ids: List[str],
        title: str,
        body: str,
        data: Optional[dict] = None,
    ) -> dict:
        if not user_ids:
            return {"sent": 0, "skipped": 0, "configured": self._ensure_initialized()}

        tokens = [
            row.token
            for row in db.query(DeviceToken)
            .filter(DeviceToken.user_id.in_(user_ids), DeviceToken.is_active.is_(True))
            .all()
        ]
        if not tokens:
            return {"sent": 0, "skipped": 0, "configured": self._ensure_initialized(), "reason": "No registered device tokens."}

        if not self._ensure_initialized():
            return {
                "sent": 0,
                "skipped": len(tokens),
                "configured": False,
                "reason": "FIREBASE_CREDENTIALS_JSON not configured.",
            }

        try:
            from firebase_admin import messaging

            msg = messaging.MulticastMessage(
                notification=messaging.Notification(title=title, body=body),
                data={k: str(v) for k, v in (data or {}).items()},
                tokens=tokens[:500],
            )
            batch_response = messaging.send_each_for_multicast(msg)
            deactivated = 0
            for idx, resp in enumerate(batch_response.responses):
                if not resp.success and idx < len(tokens):
                    err_code = getattr(resp.exception, "code", "")
                    if err_code in {"UNREGISTERED", "INVALID_ARGUMENT", "registration-token-not-registered"}:
                        db.query(DeviceToken).filter(DeviceToken.token == tokens[idx]).update({"is_active": False})
                        deactivated += 1
            return {
                "sent": batch_response.success_count,
                "failed": batch_response.failure_count,
                "deactivated_tokens": deactivated,
                "configured": True,
            }
        except Exception as exc:
            logger.exception("FCM multicast error")
            return {"sent": 0, "failed": len(tokens), "configured": True, "error": str(exc)}


fcm_service = FCMService()
