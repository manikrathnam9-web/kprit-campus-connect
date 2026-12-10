import json
from typing import Any, Dict, Optional

from sqlalchemy.orm import Session

from app.models.audit import AuditLog
from app.models.user import User


def record_audit_log(
    db: Session,
    *,
    action: str,
    target_type: str,
    target_id: Optional[str] = None,
    actor: Optional[User] = None,
    actor_email: Optional[str] = None,
    actor_role: Optional[str] = None,
    details: Optional[Dict[str, Any]] = None,
    ip_address: Optional[str] = None,
    status: str = "success",
) -> AuditLog:
    """Persist an immutable audit log entry."""
    entry = AuditLog(
        actor_id=actor.id if actor else None,
        actor_email=actor.email if actor else actor_email,
        actor_role=actor.role if actor else actor_role,
        action=action,
        target_type=target_type,
        target_id=target_id,
        details_json=json.dumps(details, default=str) if details else None,
        ip_address=ip_address,
        status=status,
    )
    db.add(entry)
    return entry
