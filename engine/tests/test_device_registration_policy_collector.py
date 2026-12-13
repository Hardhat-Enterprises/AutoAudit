"""Unit tests for DeviceRegistrationPolicyDataCollector (CIS 5.1.4.1)."""

from __future__ import annotations

import asyncio
from unittest.mock import AsyncMock

from collectors.entra.devices.device_registration_policy import DeviceRegistrationPolicyDataCollector


def _collect(policy: dict) -> dict:
    client = AsyncMock()
    client.get.return_value = policy
    return asyncio.run(DeviceRegistrationPolicyDataCollector().collect(client))


def test_allowed_to_join_selected_users_and_groups():
    result = _collect(
        {
            "azureADJoin": {
                "allowedToJoin": {
                    "@odata.type": "#microsoft.graph.enumeratedDeviceRegistrationMembership",
                    "users": ["user-1"],
                    "groups": ["group-1"],
                }
            }
        }
    )

    assert result["azure_ad_join_allowed_to_join_type"] == "#microsoft.graph.enumeratedDeviceRegistrationMembership"
    assert result["azure_ad_join_allowed_users"] == ["user-1"]
    assert result["azure_ad_join_allowed_groups"] == ["group-1"]


def test_allowed_to_join_all_users():
    result = _collect(
        {"azureADJoin": {"allowedToJoin": {"@odata.type": "#microsoft.graph.allDeviceRegistrationMembership"}}}
    )

    assert result["azure_ad_join_allowed_to_join_type"] == "#microsoft.graph.allDeviceRegistrationMembership"
    assert result["azure_ad_join_allowed_users"] is None


def test_allowed_to_join_missing_or_null():
    for policy in ({}, {"azureADJoin": {}}, {"azureADJoin": {"allowedToJoin": None}}):
        result = _collect(policy)
        assert result["azure_ad_join_allowed_to_join_type"] is None
