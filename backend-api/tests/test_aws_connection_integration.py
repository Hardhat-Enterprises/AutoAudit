"""Database-backed functional and ownership tests for aws connections.

Verifies authorised operations and cross-user resource isolation
following the RBAC remediation for Issue #443.
"""

from uuid import uuid4

import pytest
import pytest_asyncio

from app.core.auth import get_current_user
from app.main import app
from app.models.user import Role, User


CREATE_BODY = {
    "name": "Test AWS",
    "account_id": "123456789012",
    "access_key_id": "test-access-key-id",
    "secret_access_key": "test-secret",  # pragma: allowlist secret
    "region": "us-east-1",
}

BASE_PATH = "/v1/aws-connections"


@pytest_asyncio.fixture
async def aws_users(db_session):
    """Create two isolated database users with the same role."""
    users = []

    for _ in range(2):
        user = User(
            email=f"aws-test-{uuid4().hex}@example.com",
            hashed_password="unused",
            role=Role.AUDITOR.value,
            is_active=True,
            is_superuser=False,
            is_verified=True,
        )
        db_session.add(user)
        users.append(user)

    await db_session.flush()

    return users[0], users[1]


def authenticate_as(user):
    """Override authentication while preserving real RBAC checks."""

    async def override_current_user():
        return user

    app.dependency_overrides[get_current_user] = override_current_user


@pytest.mark.asyncio
@pytest.mark.parametrize("role", [Role.AUDITOR.value, Role.ADMIN.value])
async def test_aws_connection_owner_lifecycle(client, aws_users, db_session, role):
    owner, _ = aws_users
    owner.role = role
    await db_session.flush()

    authenticate_as(owner)

    created = await client.post(f"{BASE_PATH}/", json=CREATE_BODY)

    assert created.status_code == 201, created.text
    connection = created.json()
    connection_id = connection["id"]

    assert connection["user_id"] == owner.id
    assert "secret_access_key" not in connection
    assert "encrypted_secret_access_key" not in connection
    assert connection["account_id"] == CREATE_BODY["account_id"]

    retrieved = await client.get(f"{BASE_PATH}/{connection_id}")

    assert retrieved.status_code == 200
    assert retrieved.json()["id"] == connection_id

    updated = await client.put(
        f"{BASE_PATH}/{connection_id}",
        json={"name": "Updated aws"},
    )

    assert updated.status_code == 200
    assert updated.json()["name"] == "Updated aws"

    tested = await client.post(f"{BASE_PATH}/{connection_id}/test")

    assert tested.status_code == 200
    assert tested.json()["success"] is False
    assert (
        "Live credential validation is not yet implemented"
        in (tested.json()["message"])
    )

    deleted = await client.delete(f"{BASE_PATH}/{connection_id}")

    assert deleted.status_code == 204

    missing = await client.get(f"{BASE_PATH}/{connection_id}")

    assert missing.status_code == 404


@pytest.mark.asyncio
@pytest.mark.parametrize(
    "method, suffix, body",
    [
        ("get", "", None),
        ("put", "", {"name": "Unauthorised change"}),
        ("delete", "", None),
        ("post", "/test", None),
    ],
)
async def test_other_auditor_cannot_access_aws_connection(
    client, aws_users, method, suffix, body
):
    """Identical roles must not bypass connection ownership."""

    owner, other_user = aws_users

    authenticate_as(owner)

    created = await client.post(f"{BASE_PATH}/", json=CREATE_BODY)

    assert created.status_code == 201, created.text
    connection_id = created.json()["id"]

    authenticate_as(other_user)

    response = await getattr(client, method)(
        f"{BASE_PATH}/{connection_id}{suffix}",
        **({"json": body} if body is not None else {}),
    )

    assert response.status_code == 404
    assert response.json()["detail"] == (f"Connection {connection_id} not found")

    # Verify the original connection still exists and is unchanged.
    authenticate_as(owner)

    original = await client.get(f"{BASE_PATH}/{connection_id}")

    assert original.status_code == 200
    assert original.json()["name"] == CREATE_BODY["name"]
    assert original.json()["user_id"] == owner.id


@pytest.mark.asyncio
async def test_aws_connection_list_is_scoped_to_owner(client, aws_users):
    """Each auditor should only receive their own connections."""

    owner, other_user = aws_users

    authenticate_as(owner)

    first = await client.post(
        f"{BASE_PATH}/",
        json={**CREATE_BODY, "name": "Owner connection"},
    )

    assert first.status_code == 201, first.text
    first_id = first.json()["id"]

    authenticate_as(other_user)

    second = await client.post(
        f"{BASE_PATH}/",
        json={**CREATE_BODY, "name": "Other connection"},
    )

    assert second.status_code == 201, second.text
    second_id = second.json()["id"]

    assert first_id != second_id

    other_list = await client.get(f"{BASE_PATH}/")

    assert other_list.status_code == 200
    assert {item["id"] for item in other_list.json()} == {second_id}

    authenticate_as(owner)

    owner_list = await client.get(f"{BASE_PATH}/")

    assert owner_list.status_code == 200
    assert {item["id"] for item in owner_list.json()} == {first_id}
