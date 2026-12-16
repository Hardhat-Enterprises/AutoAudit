"""Device registration policy collector.

CIS Microsoft 365 Foundations Benchmark Controls:
    v6.0.0: 5.1.4.1, 5.1.4.2, 5.1.4.3, 5.1.4.4, 5.1.4.5

Connection Method: Microsoft Graph API
Required Scopes: Policy.Read.DeviceConfiguration
Graph Endpoint: /policies/deviceRegistrationPolicy
"""

from typing import Any

from collectors.base import BaseDataCollector
from collectors.graph_client import GraphClient


class DeviceRegistrationPolicyDataCollector(BaseDataCollector):
    """Collects device registration policy for CIS compliance evaluation.

    This collector retrieves device join settings, LAPS configuration,
    and local admin assignment settings for compliance evaluation.
    """

    async def collect(self, client: GraphClient) -> dict[str, Any]:
        """Collect device registration policy data.

        Returns:
            Dict containing:
            - device_registration_policy: The device registration policy
            - azure_ad_join_settings: Azure AD join configuration
            - local_admin_settings: Local admin assignment settings
            - laps_settings: LAPS configuration
        """
        # Get device registration policy
        policy = await client.get("/policies/deviceRegistrationPolicy", beta=True)

        # Extract key settings
        azure_ad_join = policy.get("azureADJoin", {})
        azure_ad_registration = policy.get("azureADRegistration", {})
        local_admin_password = policy.get("localAdminPassword", {})
        # Who may Entra join devices. Graph returns this as a membership object
        # (allowedToJoin), not as allowedUsers/allowedGroups fields.
        allowed_to_join = azure_ad_join.get("allowedToJoin") or {}

        # Extract local administrator assignment settings
        local_admins = azure_ad_join.get("localAdmins", {})
        registering_users = local_admins.get("registeringUsers", {})

        return {
            "device_registration_policy": policy,
            "azure_ad_join_settings": azure_ad_join,
            "local_admin_settings":local_admins,
            "global_admins_as_local_admin": local_admins.get("enableGlobalAdmins"),
            "azure_ad_join_allowed": azure_ad_join.get("isAdminConfigurable"),
            "azure_ad_join_allowed_to_join_type": allowed_to_join.get("@odata.type"),
            "azure_ad_join_allowed_users": allowed_to_join.get("users"),
            "azure_ad_join_allowed_groups": allowed_to_join.get("groups"),
            "azure_ad_registration_settings": azure_ad_registration,
            "azure_ad_registration_allowed": azure_ad_registration.get("isAdminConfigurable"),
            "local_admin_password_settings": local_admin_password,
            "laps_enabled": local_admin_password.get("isEnabled"),
            "user_device_quota": policy.get("userDeviceQuota"),
            "multi_factor_auth_configuration": policy.get("multiFactorAuthConfiguration"),
            "local_admin_registering_users_type": registering_users.get("@odata.type"),
            "enable_global_admins": local_admins.get("enableGlobalAdmins"),
        }
