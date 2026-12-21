# Manual Control Evidence Storage (26T3-BAC-RG-005)

Backend support for uploading and retrieving evidence for manual controls. The first control supported is **E8-MAC-3.6**.

Manual controls can't be answered by a collector, so the backend stores the evidence and shows it for review. It does not mark the control PASS or FAIL. Each upload starts as `pending_review`.

As agreed with the backend lead, evidence is linked directly to the control ID (not to a `scan_result_id`), so it can be stored independently of any scan.

## Endpoints

All endpoints require a logged-in user with the **auditor or admin** role (viewers get 403), the same rule as the other write endpoints such as creating scans. They are mounted under `/v1`.

| Method | Path | Purpose |
|---|---|---|
| POST | `/manual-evidence/{control_id}` | Upload an evidence file (multipart field `evidence`). Returns 201 with metadata. |
| GET | `/manual-evidence/{control_id}` | List the current user's evidence for the control (metadata only). |
| GET | `/manual-evidence/{control_id}/{evidence_id}/download` | Download the stored file. |

An unknown `control_id` returns 404. Supported controls are listed in `ALLOWED_CONTROLS` in `app/api/v1/manual_evidence.py`.

## Rules

- Allowed file types are the same as the evidence scanner (`ingestion_service.ALLOWED_EXTENSIONS`, which includes `.docx`; macro-enabled `.docm` stays blocked).
- Maximum size is 10 MB. Empty files are rejected. Rejections return 400.
- Each upload stores a SHA-256 hash of the original file.
- File contents are **encrypted at rest** with Fernet (`app/services/encryption.py`, the same `ENCRYPTION_KEY` used by the existing evidence feature) and decrypted only on download. The hash and size are of the original file.
- Only the user who uploaded a file can list or download it. Other users get an empty list or a 404.
- Downloads are served as an attachment with a sanitised filename and `X-Content-Type-Options: nosniff`.

## Database

Table `manual_control_evidence` (migration `3f9a1c7d5b20`): `id`, `user_id` (FK, cascade delete), `control_id` (indexed), `source_filename`, `sha256`, `size_bytes`, `file_bytes_encrypted`, `status` (default `pending_review`), `created_at`.

File contents are stored in the database (`file_bytes_encrypted`) for simplicity. If evidence volume grows, moving to object storage is a future option.

## Not included yet

- Reviewer approve/reject workflow (status is always `pending_review`).
- Role-based access for auditors or admins to see other users' evidence.
- Controls other than E8-MAC-3.6.

## Tests

`backend-api/tests/test_manual_evidence.py` covers authentication, the viewer restriction, upload and list, download, unknown control, empty, disallowed and oversized files, the owner-only check, and encryption at rest.
