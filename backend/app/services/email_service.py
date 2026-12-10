from dataclasses import dataclass
from email.message import EmailMessage
import logging
import smtplib
from typing import Optional

import httpx

from app.core.config import get_settings

logger = logging.getLogger("kprit.email")


@dataclass
class EmailDeliveryResult:
    delivered: bool
    provider: str
    detail: str


class EmailService:
    """Pluggable transactional email service (SMTP, SendGrid, or Console dev logger)."""

    def integration_status(self) -> dict:
        settings = get_settings()
        provider = settings.EMAIL_PROVIDER.lower()
        if provider == "smtp":
            configured = bool(settings.SMTP_HOST and settings.SMTP_USERNAME and settings.SMTP_PASSWORD)
            missing = [
                k
                for k, v in {
                    "SMTP_HOST": settings.SMTP_HOST,
                    "SMTP_USERNAME": settings.SMTP_USERNAME,
                    "SMTP_PASSWORD": settings.SMTP_PASSWORD,
                }.items()
                if not v
            ]
            return {"provider": "smtp", "configured": configured, "missing_env": missing}
        if provider == "sendgrid":
            configured = bool(settings.SENDGRID_API_KEY)
            return {
                "provider": "sendgrid",
                "configured": configured,
                "missing_env": [] if configured else ["SENDGRID_API_KEY"],
            }
        return {
            "provider": "console",
            "configured": not settings.is_production,
            "note": "Console mode logs OTP/links locally for development; configure SMTP or SendGrid for production.",
        }

    def send_email(self, to_email: str, subject: str, body_text: str) -> EmailDeliveryResult:
        settings = get_settings()
        provider = settings.EMAIL_PROVIDER.lower()

        if provider == "console":
            logger.info("[DEV EMAIL -> %s] %s\n%s", to_email, subject, body_text)
            return EmailDeliveryResult(
                delivered=True,
                provider="console",
                detail="Logged to server console (development mode).",
            )

        if provider == "smtp":
            if not (settings.SMTP_HOST and settings.SMTP_USERNAME and settings.SMTP_PASSWORD):
                return EmailDeliveryResult(
                    delivered=False,
                    provider="smtp",
                    detail="SMTP credentials missing (SMTP_HOST/SMTP_USERNAME/SMTP_PASSWORD).",
                )
            msg = EmailMessage()
            msg["Subject"] = subject
            msg["From"] = settings.EMAIL_FROM
            msg["To"] = to_email
            msg.set_content(body_text)
            try:
                with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=10) as server:
                    if settings.SMTP_USE_TLS:
                        server.starttls()
                    server.login(settings.SMTP_USERNAME, settings.SMTP_PASSWORD)
                    server.send_message(msg)
                return EmailDeliveryResult(delivered=True, provider="smtp", detail="Sent via SMTP.")
            except Exception as exc:
                logger.exception("SMTP delivery failed")
                return EmailDeliveryResult(delivered=False, provider="smtp", detail=str(exc))

        if provider == "sendgrid":
            if not settings.SENDGRID_API_KEY:
                return EmailDeliveryResult(
                    delivered=False,
                    provider="sendgrid",
                    detail="SENDGRID_API_KEY not configured.",
                )
            try:
                resp = httpx.post(
                    "https://api.sendgrid.com/v3/mail/send",
                    headers={
                        "Authorization": f"Bearer {settings.SENDGRID_API_KEY}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "personalizations": [{"to": [{"email": to_email}]}],
                        "from": {"email": settings.EMAIL_FROM},
                        "subject": subject,
                        "content": [{"type": "text/plain", "value": body_text}],
                    },
                    timeout=10.0,
                )
                if 200 <= resp.status_code < 300:
                    return EmailDeliveryResult(delivered=True, provider="sendgrid", detail="Sent via SendGrid.")
                return EmailDeliveryResult(
                    delivered=False,
                    provider="sendgrid",
                    detail=f"SendGrid HTTP {resp.status_code}",
                )
            except Exception as exc:
                logger.exception("SendGrid delivery failed")
                return EmailDeliveryResult(delivered=False, provider="sendgrid", detail=str(exc))

        return EmailDeliveryResult(
            delivered=False,
            provider=provider,
            detail=f"Unsupported EMAIL_PROVIDER: {provider}",
        )

    def send_verification_email(
        self, to_email: str, full_name: str, otp_code: str, verification_link: str
    ) -> EmailDeliveryResult:
        subject = "Verify your KPRIT Campus Connect account"
        body = (
            f"Hello {full_name},\n\n"
            f"Your KPRIT Campus Connect email verification OTP is: {otp_code}\n"
            f"This OTP expires in 15 minutes.\n\n"
            f"Or verify directly using this secure link:\n{verification_link}\n\n"
            f"If you did not register on KPRIT Campus Connect, please ignore this email.\n"
        )
        return self.send_email(to_email, subject, body)

    def send_password_reset_email(
        self, to_email: str, full_name: str, otp_code: str, reset_link: Optional[str] = None
    ) -> EmailDeliveryResult:
        subject = "KPRIT Campus Connect — Password Reset Code"
        body = (
            f"Hello {full_name},\n\n"
            f"Use this verification code to reset your password: {otp_code}\n"
            f"This code expires in 15 minutes.\n"
        )
        if reset_link:
            body += f"\nReset token reference: {reset_link}\n"
        return self.send_email(to_email, subject, body)


email_service = EmailService()
