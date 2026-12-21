"""Pydantic schemas for manual control evidence."""

from datetime import datetime

from pydantic import BaseModel, ConfigDict


class ManualControlEvidenceRead(BaseModel):
    """Evidence metadata. The file contents are only available via download."""

    id: int
    user_id: int
    control_id: str
    source_filename: str
    sha256: str
    size_bytes: int
    status: str
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)
