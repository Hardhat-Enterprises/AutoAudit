"""Unit tests for PrivilegedRolesDataCollector (CIS 1.1.3)."""

from __future__ import annotations

import asyncio
from unittest.mock import AsyncMock

from collectors.entra.roles.privileged_roles import PrivilegedRolesDataCollector

ROLE = {"id": "role-ga", "displayName": "Global Administrator"}


def _user(user_id: str) -> dict:
    return {"@odata.type": "#microsoft.graph.user", "id": user_id, "userPrincipalName": f"{user_id}@contoso.com"}


def _collect(members: list[dict], group_members: dict[str, object]) -> dict:
    async def expand(group_id: str) -> list[dict]:
        found = group_members[group_id]
        if isinstance(found, Exception):
            raise found
        return found

    client = AsyncMock()
    client.get_directory_roles.return_value = [ROLE]
    client.get_role_members.return_value = members
    client.get_group_transitive_user_members.side_effect = expand
    return asyncio.run(PrivilegedRolesDataCollector().collect(client))


def test_group_members_are_counted_once():
    group = {"@odata.type": "#microsoft.graph.group", "id": "admins"}
    result = _collect(
        [_user("u1"), _user("u2"), group],
        {"admins": [_user("u2"), _user("u3"), _user("u4"), _user("u5")]},
    )

    assert result["global_admin_count"] == 5
    assert sorted(result["global_admins"]) == [f"u{i}@contoso.com" for i in range(1, 6)]
    assert "error" not in result


def test_failed_group_expansion_is_reported():
    group = {"@odata.type": "#microsoft.graph.group", "id": "admins"}
    result = _collect([_user("u1"), _user("u2"), group], {"admins": RuntimeError("403 Forbidden")})

    assert "admins" in result["error"]
