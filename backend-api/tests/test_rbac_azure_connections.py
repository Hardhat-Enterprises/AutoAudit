"""RBAC regression tests for Azure connection endpoints.

Azure connection endpoints require auditor-or-above permissions
for create, update, delete and test operations.

Authenticated viewers retain read access to their own connections.

Regression tests for access control weaknesses identified in Issue #443.
"""

import pytest

from tests.conftest import AUDITOR_FORBIDDEN_DETAIL


CREATE_BODY = {
    "name": "Test Azure",
    "tenant_id": "00000000-0000-0000-0000-000000000001",
    "client_id": "00000000-0000-0000-0000-000000000002",
    "subscription_id": "00000000-0000-0000-0000-000000000003",
    "client_secret": "test-secret",  # pragma: allowlist secret
}


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "method, path, body",
    [
        ("post", "/v1/azure-connections/", CREATE_BODY),
        ("put", "/v1/azure-connections/1", {"name": "Updated"}),
        ("delete", "/v1/azure-connections/1", None),
        ("post", "/v1/azure-connections/1/test", None),
    ],
)
async def test_viewer_cannot_modify_azure_connections(
    client_factory, viewer_user, method, path, body
):
    async with client_factory(viewer_user) as client:
        response = await getattr(client, method)(
            path, **({"json": body} if body is not None else {})
        )

    assert response.status_code == 403
    assert response.json()["detail"] == AUDITOR_FORBIDDEN_DETAIL


@pytest.mark.asyncio
async def test_viewer_can_list_azure_connections(client_factory, viewer_user):
    async with client_factory(viewer_user) as client:
        response = await client.get("/v1/azure-connections/")

    assert response.status_code == 200
    assert response.json() == []


@pytest.mark.asyncio
async def test_viewer_can_get_azure_connection_not_found(client_factory, viewer_user):
    async with client_factory(viewer_user) as client:
        response = await client.get("/v1/azure-connections/1")

    assert response.status_code == 404
    assert response.json()["detail"] == "Connection 1 not found"


@pytest.mark.asyncio
@pytest.mark.parametrize("role_fixture", ["auditor_user", "admin_user"])
async def test_authorised_user_can_create_azure_connection(
    client_factory, request, role_fixture
):
    user = request.getfixturevalue(role_fixture)

    async with client_factory(user) as client:
        response = await client.post("/v1/azure-connections/", json=CREATE_BODY)

    assert response.status_code == 201
    data = response.json()
    assert data["user_id"] == user.id
    assert data["name"] == CREATE_BODY["name"]
    assert "client_secret" not in data
    assert "encrypted_client_secret" not in data
