from dataclasses import dataclass
from typing import Optional

import httpx
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.roster import InstitutionalRosterEntry


@dataclass
class RosterVerificationResult:
    verified: bool
    mode: str
    student_id: str
    department: Optional[str] = None
    is_demo_record: bool = False
    reason: str = ""


class RosterIntegrationNotConfiguredError(Exception):
    """Raised when external institutional roster API is selected without credentials."""


class RosterVerificationService:
    """Validates Student IDs against KPRIT authorized roster DB or institutional identity API."""

    def integration_status(self, db: Optional[Session] = None) -> dict:
        settings = get_settings()
        mode = settings.ROSTER_VERIFICATION_MODE.lower()
        if mode == "external_api":
            configured = bool(settings.INSTITUTIONAL_ROSTER_API_URL and settings.INSTITUTIONAL_ROSTER_API_KEY)
            missing = [
                k
                for k, v in {
                    "INSTITUTIONAL_ROSTER_API_URL": settings.INSTITUTIONAL_ROSTER_API_URL,
                    "INSTITUTIONAL_ROSTER_API_KEY": settings.INSTITUTIONAL_ROSTER_API_KEY,
                }.items()
                if not v
            ]
            return {
                "mode": "external_api",
                "configured": configured,
                "missing_env": missing,
            }

        total_entries = 0
        demo_entries = 0
        if db is not None:
            total_entries = db.query(InstitutionalRosterEntry).filter(InstitutionalRosterEntry.is_active.is_(True)).count()
            demo_entries = (
                db.query(InstitutionalRosterEntry)
                .filter(InstitutionalRosterEntry.is_active.is_(True), InstitutionalRosterEntry.is_demo.is_(True))
                .count()
            )
        return {
            "mode": "database",
            "configured": total_entries > 0,
            "active_roster_entries": total_entries,
            "demo_roster_entries": demo_entries,
            "note": (
                "Database roster active. Import official KPRIT student roll numbers via Admin Roster API or connect INSTITUTIONAL_ROSTER_API_URL."
            ),
        }

    def verify_student_id(
        self,
        db: Session,
        student_id: str,
        department: Optional[str] = None,
    ) -> RosterVerificationResult:
        settings = get_settings()
        normalized_id = student_id.strip().upper()
        mode = settings.ROSTER_VERIFICATION_MODE.lower()

        if mode == "external_api":
            if not (settings.INSTITUTIONAL_ROSTER_API_URL and settings.INSTITUTIONAL_ROSTER_API_KEY):
                raise RosterIntegrationNotConfiguredError(
                    "Institutional Student ID API is selected (ROSTER_VERIFICATION_MODE=external_api) "
                    "but INSTITUTIONAL_ROSTER_API_URL / INSTITUTIONAL_ROSTER_API_KEY are not configured."
                )
            try:
                resp = httpx.get(
                    settings.INSTITUTIONAL_ROSTER_API_URL,
                    params={"student_id": normalized_id},
                    headers={"Authorization": f"Bearer {settings.INSTITUTIONAL_ROSTER_API_KEY}"},
                    timeout=10.0,
                )
                if resp.status_code == 200:
                    data = resp.json()
                    if data.get("active") is True or data.get("verified") is True:
                        return RosterVerificationResult(
                            verified=True,
                            mode="external_api",
                            student_id=normalized_id,
                            department=data.get("department") or department,
                            reason="Verified via institutional identity service.",
                        )
                return RosterVerificationResult(
                    verified=False,
                    mode="external_api",
                    student_id=normalized_id,
                    reason="Student ID not found or inactive in institutional identity service.",
                )
            except httpx.HTTPError as exc:
                raise RosterIntegrationNotConfiguredError(
                    f"Institutional identity service unreachable: {exc}"
                ) from exc

        # Default: authorized local/production database roster table
        query = db.query(InstitutionalRosterEntry).filter(
            InstitutionalRosterEntry.student_id == normalized_id,
            InstitutionalRosterEntry.is_active.is_(True),
        )
        if settings.is_production:
            query = query.filter(InstitutionalRosterEntry.is_demo.is_(False))
        entry = query.first()
        if not entry:
            return RosterVerificationResult(
                verified=False,
                mode="database",
                student_id=normalized_id,
                reason="Student ID is not present in the authorized KPRIT roster. Contact Campus Admin to enroll your roll number.",
            )

        return RosterVerificationResult(
            verified=True,
            mode="database",
            student_id=normalized_id,
            department=entry.department,
            is_demo_record=entry.is_demo,
            reason="Verified against authorized KPRIT roster.",
        )


roster_service = RosterVerificationService()
