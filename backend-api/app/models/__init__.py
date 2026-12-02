"""Database models for the AutoAudit backend API."""

from app.models.user import User, Role
from app.models.oauth_account import OAuthAccount
from app.models.m365_connection import M365Connection
from app.models.azure_connection import AzureConnection
from app.models.gcp_connection import GCPConnection
from app.models.aws_connection import AWSConnection
from app.models.platform import Platform
from app.models.scan_result import ScanResult
from app.models.manual_scan_result_detail import ManualScanResultDetail
from app.models.compliance import Scan
from app.models.evidence_validation import EvidenceValidation
from app.models.contact import ContactSubmission, SubmissionNote, SubmissionHistory
from app.models.user_settings import UserSettings
from app.models.control_verification_template import ControlVerificationTemplate
from app.models.manual_control_evidence import ManualControlEvidence

__all__ = [
    "User",
    "Role",
    "OAuthAccount",
    "M365Connection",
    "AzureConnection",
    "GCPConnection",
    "AWSConnection",
    "Platform",
    "ScanResult",
    "ManualScanResultDetail",
    "Scan",
    "EvidenceValidation",
    "ContactSubmission",
    "SubmissionNote",
    "SubmissionHistory",
    "UserSettings",
    "ControlVerificationTemplate",
    "ManualControlEvidence",
]
