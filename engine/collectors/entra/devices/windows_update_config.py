"""Windows Update for Business configuration collector.

Essential Eight Benchmark Controls:
    E8-POS-1.1: Operating system patches applied within the required timeframe

Connection Method: Microsoft Graph API
Required Scopes: DeviceManagementConfiguration.Read.All
Graph Endpoints:
    /v1.0/deviceManagement/deviceConfigurations (Windows Update for Business profiles)
"""

from typing import Any

from collectors.base import BaseDataCollector
from collectors.graph_client import GraphClient


NO_PROFILE_RESULT: dict[str, Any] = {
    "profiles_found": 0,
    "rings": [],
}


UPDATE_RING_TYPE = "#microsoft.graph.windowsupdateforbusinessconfiguration"


def _may_be_update_ring(config: dict) -> bool:
    """Keep update rings, and any row whose type can't be read.

    Only a row whose @odata.type names another configuration type is dropped.
    A row with an empty or non-string type is kept so the policy can report
    it as unverified rather than silently ignoring a possible ring. The E8
    policy matches the same exact type.
    """
    odata_type = config.get("@odata.type")
    if not isinstance(odata_type, str) or not odata_type.strip():
        return True
    return odata_type.lower() == UPDATE_RING_TYPE


class WindowsUpdateConfigDataCollector(BaseDataCollector):
    """Collects Windows Update for Business ring configuration from Intune.

    ASD ML1 requires patches to be applied within two weeks on the highest-risk
    system class. Where a tenant defines multiple update rings, a single
    permissive ring undermines the control, so every ring is returned and the
    policy judges each one.

    Values are passed through as Graph returned them. A missing field stays
    null rather than becoming 0 or false, so the policy can tell it's missing.
    """

    async def collect(self, client: GraphClient) -> dict[str, Any]:
        """Collect Windows Update for Business configuration data."""
        configs = await client.get_all_pages("/deviceManagement/deviceConfigurations")
        configs = [config if isinstance(config, dict) else {} for config in configs]
        rings = [
            {
                "profile_type": config.get("@odata.type"),
                "profile_name": config.get("displayName"),
                "quality_updates_deferral_days": config.get("qualityUpdatesDeferralPeriodInDays"),
                "quality_updates_deadline_days": config.get("deadlineForQualityUpdatesInDays"),
                "deadline_grace_period_days": config.get("deadlineGracePeriodInDays"),
                "quality_updates_paused": config.get("qualityUpdatesPaused"),
            }
            for config in configs
            if _may_be_update_ring(config)
        ]

        if not rings:
            # A tenant managed by Windows Autopatch returns no Windows Update for
            # Business profiles despite a sound patching posture. The policy
            # surfaces this as a distinct message requiring manual verification.
            return dict(NO_PROFILE_RESULT, rings=[])

        return {"profiles_found": len(rings), "rings": rings}
