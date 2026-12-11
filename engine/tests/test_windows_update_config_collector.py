"""Unit tests for WindowsUpdateConfigDataCollector.

The collector returns every update ring with Graph's values as-is; the policy
judges them. Async collect() is run via asyncio.run() because pytest-asyncio
isn't installed.
"""

from __future__ import annotations

import asyncio
from unittest.mock import AsyncMock

from collectors.entra.devices.windows_update_config import (
    WindowsUpdateConfigDataCollector,
)

WUFB = "#microsoft.graph.windowsUpdateForBusinessConfiguration"


def _collect(configs: list) -> dict:
    client = AsyncMock()
    client.get_all_pages.return_value = configs
    return asyncio.run(WindowsUpdateConfigDataCollector().collect(client))


def test_returns_every_ring():
    result = _collect(
        [
            {
                "@odata.type": WUFB,
                "displayName": "Slow ring",
                "qualityUpdatesDeferralPeriodInDays": 18,
                "deadlineForQualityUpdatesInDays": 2,
                "deadlineGracePeriodInDays": 0,
                "qualityUpdatesPaused": False,
            },
            {
                "@odata.type": WUFB,
                "displayName": "No deadline",
                "qualityUpdatesDeferralPeriodInDays": 3,
                "deadlineForQualityUpdatesInDays": None,
            },
            {"@odata.type": "#microsoft.graph.windows10GeneralConfiguration"},
        ]
    )

    assert result["profiles_found"] == 2
    assert result["rings"][0] == {
        "profile_type": WUFB,
        "profile_name": "Slow ring",
        "quality_updates_deferral_days": 18,
        "quality_updates_deadline_days": 2,
        "deadline_grace_period_days": 0,
        "quality_updates_paused": False,
    }
    assert result["rings"][1]["profile_name"] == "No deadline"
    assert result["rings"][1]["quality_updates_deadline_days"] is None


def test_untyped_rows_are_kept_and_type_matched_exactly():
    result = _collect(
        [
            {"displayName": "Untyped"},
            {"@odata.type": "", "displayName": "Blank type"},
            {"@odata.type": "#MICROSOFT.GRAPH.WINDOWSUPDATEFORBUSINESSCONFIGURATION", "displayName": "Ring"},
            {"@odata.type": "#microsoft.graph.windowsUpdateForBusinessConfigurationV2", "displayName": "Other"},
        ]
    )

    assert [r["profile_name"] for r in result["rings"]] == ["Untyped", "Blank type", "Ring"]


def test_no_rings():
    result = _collect([{"@odata.type": "#microsoft.graph.windows10GeneralConfiguration"}])

    assert result == {"profiles_found": 0, "rings": []}
