"""Tests for manual control evidence storage and retrieval (E8-MAC-3.6)."""

import uuid

CONTROL = "E8-MAC-3.6"
URL = f"/v1/manual-evidence/{CONTROL}"
CONTENT = b"Quarterly macro review record: reviewed, no changes required."


def _file(name="review.txt", content=CONTENT):
    return {"evidence": (name, content, "application/octet-stream")}


async def _login_second_user(client):
    """Register and log in a different user on the same client."""
    email = f"test-{uuid.uuid4().hex}@example.com"
    password = "Sup3r-Secret-Test-Pw!"  # nosec B105 # pragma: allowlist secret
    resp = await client.post(
        "/v1/auth/register", json={"email": email, "password": password}
    )
    assert resp.status_code == 201, resp.text  # nosec B101
    resp = await client.post(
        "/v1/auth/login", data={"username": email, "password": password}
    )
    assert resp.status_code == 204, resp.text  # nosec B101


async def test_upload_requires_auth(client):
    resp = await client.post(URL, files=_file())
    assert resp.status_code == 401  # nosec B101


async def test_upload_and_list(auth_client):
    resp = await auth_client.post(URL, files=_file())
    assert resp.status_code == 201, resp.text  # nosec B101
    body = resp.json()
    assert body["control_id"] == CONTROL  # nosec B101
    assert body["source_filename"] == "review.txt"  # nosec B101
    assert body["status"] == "pending_review"  # nosec B101
    assert body["size_bytes"] == len(CONTENT)  # nosec B101
    assert len(body["sha256"]) == 64  # nosec B101
    assert "file_bytes" not in body  # nosec B101

    listing = await auth_client.get(URL)
    assert listing.status_code == 200, listing.text  # nosec B101
    assert [e["id"] for e in listing.json()] == [body["id"]]  # nosec B101


async def test_download_returns_original_file(auth_client):
    created = (await auth_client.post(URL, files=_file())).json()
    resp = await auth_client.get(f"{URL}/{created['id']}/download")
    assert resp.status_code == 200, resp.text  # nosec B101
    assert resp.content == CONTENT  # nosec B101
    assert "review.txt" in resp.headers["content-disposition"]  # nosec B101


async def test_unknown_control_returns_404(auth_client):
    resp = await auth_client.post("/v1/manual-evidence/E8-MAC-9.9", files=_file())
    assert resp.status_code == 404  # nosec B101
    resp = await auth_client.get("/v1/manual-evidence/E8-MAC-9.9")
    assert resp.status_code == 404  # nosec B101


async def test_empty_file_rejected(auth_client):
    resp = await auth_client.post(URL, files=_file(content=b""))
    assert resp.status_code == 400, resp.text  # nosec B101
    assert "Empty" in resp.json()["detail"]  # nosec B101


async def test_disallowed_extension_rejected(auth_client):
    resp = await auth_client.post(URL, files=_file(name="run.exe"))
    assert resp.status_code == 400, resp.text  # nosec B101
    assert "not permitted" in resp.json()["detail"]  # nosec B101


async def test_oversized_file_rejected(auth_client):
    big = b"a" * (10 * 1024 * 1024 + 1)
    resp = await auth_client.post(URL, files=_file(content=big))
    assert resp.status_code == 400, resp.text  # nosec B101
    assert "10 MB" in resp.json()["detail"]  # nosec B101


async def test_other_user_cannot_see_or_download(auth_client):
    created = (await auth_client.post(URL, files=_file())).json()

    await _login_second_user(auth_client)

    listing = await auth_client.get(URL)
    assert listing.status_code == 200  # nosec B101
    assert listing.json() == []  # nosec B101

    resp = await auth_client.get(f"{URL}/{created['id']}/download")
    assert resp.status_code == 404  # nosec B101
