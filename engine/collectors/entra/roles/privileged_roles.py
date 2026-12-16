"""Privileged roles data collector.

CIS-1.1.3: Ensure that between two and four global admins are designated.
Maintain 2-4 global administrators for operational continuity and security.
"""

from typing import Any

from collectors.base import BaseDataCollector
from collectors.graph_client import GraphClient

USER_TYPE = "#microsoft.graph.user"
GROUP_TYPE = "#microsoft.graph.group"


class PrivilegedRolesDataCollector(BaseDataCollector):
    """Collects global admin count and members."""

    GLOBAL_ADMIN_ROLE_NAME = "Global Administrator"

    async def collect(self, client: GraphClient) -> dict[str, Any]:
        """Collect global admin information.

        Returns:
            Dict with:
            - global_admin_count: Number of global admins
            - global_admins: List of UPNs
            - global_admin_details: List of admin details (id, UPN, displayName)
        """
        # Get all directory roles
        roles = await client.get_directory_roles()

        # Find Global Administrator role
        global_admin_role = None
        for role in roles:
            if role.get("displayName") == self.GLOBAL_ADMIN_ROLE_NAME:
                global_admin_role = role
                break

        if not global_admin_role:
            return {
                "global_admin_count": 0,
                "global_admins": [],
                "global_admin_details": [],
                "error": "Global Administrator role not found",
            }

        # Get members of the Global Administrator role. A role-assignable group
        # can hold the role, and CIS counts each of its users, so groups are
        # expanded to their users (including nested groups). A user assigned
        # both directly and through a group counts once.
        members = await client.get_role_members(global_admin_role["id"])

        users: list[dict[str, Any]] = []
        errors: list[str] = []
        for member in members:
            member_type = member.get("@odata.type")
            if member_type == USER_TYPE:
                users.append(member)
            elif member_type == GROUP_TYPE:
                try:
                    users.extend(await client.get_group_transitive_user_members(member["id"]))
                except Exception as exc:
                    errors.append(f"Could not expand group {member.get('id')}: {exc}")

        global_admins = list({
            u.get("id"): {
                "id": u.get("id"),
                "userPrincipalName": u.get("userPrincipalName"),
                "displayName": u.get("displayName"),
            }
            for u in users
        }.values())

        result: dict[str, Any] = {
            "global_admin_count": len(global_admins),
            "global_admins": [ga["userPrincipalName"] for ga in global_admins],
            "global_admin_details": global_admins,
        }
        # A group that couldn't be expanded leaves the count short, so 1.1.3
        # reports evidence unavailable rather than judging it.
        if errors:
            result["error"] = "; ".join(errors)
        return result
