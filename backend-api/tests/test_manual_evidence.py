"""Tests for manual control evidence storage and retrieval (E8-MAC-3.6)."""

import uuid

import pytest_asyncio
from sqlalchemy import select, update

from app.models.manual_control_evidence import ManualControlEvidence
from app.models.user import Role, User
from app.services.encryption import decrypt_bytes

CONTROL = "E8-MAC-3.6"
URL = f"/v1/manual-evidence/{CONTROL}"
CONTENT = b"Quarterly macro review record: reviewed, no changes required."


def _file(name="review.txt", content=CONTENT):
    return {"evidence": (name, content, "application/octet-stream")}


async def _set_role(db_session, email, role):
    await db_session.execute(
        update(User).where(User.email == email).values(role=role.value)
    )
    await db_session.commit()


@pytest_asyncio.fixture
async def auditor_client(auth_client, registered_user, db_session):
    """Logged-in client whose user has the auditor role (new users are viewers)."""
    await _set_role(db_session, registered_user[0], Role.AUDITOR)
    return auth_client


async def _login_second_user(client, db_session):
    """Register, promote to auditor and log in a different user on the same client."""
    email = f"test-{uuid.uuid4().hex}@example.com"
    password = "Sup3r-Secret-Test-Pw!"  # nosec B105 # pragma: allowlist secret
    resp = await client.post(
        "/v1/auth/register", json={"email": email, "password": password}
    )
    assert resp.status_code == 201, resp.text  # nosec B101
    await _set_role(db_session, email, Role.AUDITOR)
    resp = await client.post(
        "/v1/auth/login", data={"username": email, "password": password}
    )
    assert resp.status_code == 204, resp.text  # nosec B101


async def test_upload_requires_auth(client):
    resp = await client.post(URL, files=_file())
    assert resp.status_code == 401  # nosec B101


async def test_upload_and_list(auditor_client):
    resp = await auditor_client.post(URL, files=_file())
    assert resp.status_code == 201, resp.text  # nosec B101
    body = resp.json()
    assert body["control_id"] == CONTROL  # nosec B101
    assert body["source_filename"] == "review.txt"  # nosec B101
    assert body["status"] == "pending_review"  # nosec B101
    assert body["size_bytes"] == len(CONTENT)  # nosec B101
    assert len(body["sha256"]) == 64  # nosec B101
    assert "file_bytes" not in body  # nosec B101

    listing = await auditor_client.get(URL)
    assert listing.status_code == 200, listing.text  # nosec B101
    assert [e["id"] for e in listing.json()] == [body["id"]]  # nosec B101


async def test_download_returns_original_file(auditor_client):
    created = (await auditor_client.post(URL, files=_file())).json()
    resp = await auditor_client.get(f"{URL}/{created['id']}/download")
    assert resp.status_code == 200, resp.text  # nosec B101
    assert resp.content == CONTENT  # nosec B101
    assert "review.txt" in resp.headers["content-disposition"]  # nosec B101


async def test_unknown_control_returns_404(auditor_client):
    resp = await auditor_client.post("/v1/manual-evidence/E8-MAC-9.9", files=_file())
    assert resp.status_code == 404  # nosec B101
    resp = await auditor_client.get("/v1/manual-evidence/E8-MAC-9.9")
    assert resp.status_code == 404  # nosec B101


async def test_empty_file_rejected(auditor_client):
    resp = await auditor_client.post(URL, files=_file(content=b""))
    assert resp.status_code == 400, resp.text  # nosec B101
    assert "Empty" in resp.json()["detail"]  # nosec B101


async def test_disallowed_extension_rejected(auditor_client):
    resp = await auditor_client.post(URL, files=_file(name="run.exe"))
    assert resp.status_code == 400, resp.text  # nosec B101
    assert "not permitted" in resp.json()["detail"]  # nosec B101


async def test_oversized_file_rejected(auditor_client):
    big = b"a" * (10 * 1024 * 1024 + 1)
    resp = await auditor_client.post(URL, files=_file(content=big))
    assert resp.status_code == 400, resp.text  # nosec B101
    assert "10 MB" in resp.json()["detail"]  # nosec B101


async def test_other_user_cannot_see_or_download(auditor_client, db_session):
    created = (await auditor_client.post(URL, files=_file())).json()

    await _login_second_user(auditor_client, db_session)

    listing = await auditor_client.get(URL)
    assert listing.status_code == 200  # nosec B101
    assert listing.json() == []  # nosec B101

    resp = await auditor_client.get(f"{URL}/{created['id']}/download")
    assert resp.status_code == 404  # nosec B101


async def test_viewer_cannot_upload(auth_client):
    """New users are viewers and may not upload evidence."""
    resp = await auth_client.post(URL, files=_file())
    assert resp.status_code == 403, resp.text  # nosec B101


async def test_file_is_encrypted_at_rest(auditor_client, db_session):
    created = (await auditor_client.post(URL, files=_file())).json()
    result = await db_session.execute(
        select(ManualControlEvidence).where(ManualControlEvidence.id == created["id"])
    )
    stored = result.scalar_one().file_bytes_encrypted
    assert CONTENT not in stored  # nosec B101
    assert decrypt_bytes(stored) == CONTENT  # nosec B101
