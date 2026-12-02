"""Manual control evidence API: store and retrieve evidence for manual controls."""

import hashlib
import os
import re

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from cryptography.fernet import InvalidToken
from fastapi.responses import Response
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import defer

from app.core.permissions import require_auditor_or_above
from app.db.session import get_async_session
from app.ingestion_service import MAX_FILE_SIZE_BYTES, validate_file_extension
from app.models.manual_control_evidence import ManualControlEvidence
from app.models.user import User
from app.schemas.manual_control_evidence import ManualControlEvidenceRead
from app.services.encryption import decrypt_bytes, encrypt_bytes

router = APIRouter(prefix="/manual-evidence", tags=["Manual Evidence"])

# Manual controls that accept uploaded evidence. Extend as more are agreed.
ALLOWED_CONTROLS = {"E8-MAC-3.6"}


def _check_control(control_id: str) -> None:
    if control_id not in ALLOWED_CONTROLS:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Unknown manual control",
        )


def _safe_filename(name: str) -> str:
    """Strip any path and unsafe characters so the name is safe in a header."""
    base = os.path.basename(name.replace("\\", "/"))
    return re.sub(r"[^A-Za-z0-9._-]", "_", base) or "evidence"


@router.post(
    "/{control_id}",
    response_model=ManualControlEvidenceRead,
    status_code=status.HTTP_201_CREATED,
)
async def upload_manual_evidence(
    control_id: str,
    evidence: UploadFile = File(...),
    current_user: User = Depends(require_auditor_or_above),
    db: AsyncSession = Depends(get_async_session),
):
    """Upload an evidence file for a manual control (auditor or admin)."""
    _check_control(control_id)

    filename = evidence.filename or ""
    if not validate_file_extension(filename):
        raise HTTPException(
            status_code=400,
            detail="Security Violation: File extension is not permitted or malformed.",
        )

    # Read one byte past the limit so oversized files are rejected without
    # loading an unbounded upload into memory.
    content = await evidence.read(MAX_FILE_SIZE_BYTES + 1)
    if not content:
        raise HTTPException(status_code=400, detail="Empty upload")
    if len(content) > MAX_FILE_SIZE_BYTES:
        raise HTTPException(
            status_code=400,
            detail="Security Violation: File size exceeds 10 MB limit",
        )

    record = ManualControlEvidence(
        user_id=current_user.id,
        control_id=control_id,
        source_filename=filename[:512],
        sha256=hashlib.sha256(content).hexdigest(),
        size_bytes=len(content),
        file_bytes_encrypted=encrypt_bytes(content),
    )
    db.add(record)
    await db.commit()
    await db.refresh(record)
    return record


@router.get("/{control_id}", response_model=list[ManualControlEvidenceRead])
async def list_manual_evidence(
    control_id: str,
    current_user: User = Depends(require_auditor_or_above),
    db: AsyncSession = Depends(get_async_session),
):
    """List the current user's evidence for a manual control."""
    _check_control(control_id)
    result = await db.execute(
        select(ManualControlEvidence)
        .options(defer(ManualControlEvidence.file_bytes_encrypted))
        .where(
            ManualControlEvidence.control_id == control_id,
            ManualControlEvidence.user_id == current_user.id,
        )
        .order_by(ManualControlEvidence.created_at.desc(), ManualControlEvidence.id.desc())
    )
    return result.scalars().all()


@router.get("/{control_id}/{evidence_id}/download")
async def download_manual_evidence(
    control_id: str,
    evidence_id: int,
    current_user: User = Depends(require_auditor_or_above),
    db: AsyncSession = Depends(get_async_session),
):
    """Download a stored evidence file. Only the uploader can access it."""
    _check_control(control_id)
    result = await db.execute(
        select(ManualControlEvidence).where(
            ManualControlEvidence.id == evidence_id,
            ManualControlEvidence.control_id == control_id,
            ManualControlEvidence.user_id == current_user.id,
        )
    )
    record = result.scalar_one_or_none()
    if record is None:
        raise HTTPException(status_code=404, detail="Evidence not found")

    try:
        content = decrypt_bytes(record.file_bytes_encrypted)
    except InvalidToken:
        raise HTTPException(
            status_code=500, detail="Stored evidence could not be decrypted"
        )

    return Response(
        content=content,
        media_type="application/octet-stream",
        headers={
            "Content-Disposition": f'attachment; filename="{_safe_filename(record.source_filename)}"',
            "X-Content-Type-Options": "nosniff",
        },
    )
