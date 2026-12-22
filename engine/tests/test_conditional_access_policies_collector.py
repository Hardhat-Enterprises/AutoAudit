"""Unit tests for ConditionalAccessPoliciesDataCollector's MFA grouping.

Async collect() is run via asyncio.run() because pytest-asyncio isn't installed.
"""

from __future__ import annotations

import asyncio
import json
import shutil
import subprocess
from pathlib import Path
from unittest.mock import AsyncMock

import pytest

from collectors.entra.conditional_access.conditional_access_policies import (
    ConditionalAccessPoliciesDataCollector,
)


def _policy(policy_id: str, built_in_controls: object) -> dict:
    return {
        "id": policy_id,
        "displayName": policy_id,
        "state": "enabled",
        "conditions": {},
        "grantControls": {"operator": "OR", "builtInControls": built_in_controls},
    }


def _collect(policies: list[dict]) -> dict:
    client = AsyncMock()
    client.get_conditional_access_policies.return_value = policies
    return asyncio.run(ConditionalAccessPoliciesDataCollector().collect(client))


def test_mfa_grouping():
    # Unrecognised controls and strengths are passed on for 5.2.2.2 to judge;
    # known non-MFA controls and session-only policies are not.
    strength = _policy("strength", [])
    strength["grantControls"]["authenticationStrength"] = {
        "id": "00000000-0000-0000-0000-000000000002"
    }
    session_only = _policy("session-only", [])
    session_only["grantControls"] = None
    policies = [
        _policy("mfa", ["mfa"]),
        _policy("block", ["block"]),
        _policy("future", ["unknownFutureValue"]),
        strength,
        session_only,
    ]

    assert [p["id"] for p in _collect(policies)["policies_requiring_mfa"]] == [
        "mfa",
        "future",
        "strength",
    ]


@pytest.mark.parametrize("built_in_controls", ["mfa", [None]])
def test_malformed_built_in_controls_passed_on_unchanged(built_in_controls):
    # A malformed value isn't read as MFA (a string would substring-match);
    # the policy is passed on as-is for 5.2.2.2 to report as malformed.
    result = _collect([_policy("odd", built_in_controls)])

    assert (
        result["policies_requiring_mfa"][0]["grantControls"]["builtInControls"]
        == built_in_controls
    )


POLICY_5_2_2_9 = (
    Path(__file__).resolve().parents[1]
    / "policies/cis/microsoft-365-foundations/v6.0.0/5.2.2.9_managed_device_required.rego"
)


# 5.2.2.9 reads policies_requiring_compliant_device. Its results must stay as
# "passed" for a policy whose builtInControls list contains a null.
@pytest.mark.skipif(shutil.which("opa") is None, reason="OPA is not on PATH")
def test_5_2_2_9_result_unchanged_for_list_with_null(tmp_path):
    policy = _policy("device", ["compliantDevice", None])
    policy["conditions"] = {
        "users": {"includeUsers": ["All"]},
        "applications": {"includeApplications": ["All"]},
    }
    collected = _collect([policy])

    input_path = tmp_path / "input.json"
    input_path.write_text(json.dumps(collected), encoding="utf-8")
    output = subprocess.run(
        [
            "opa",
            "eval",
            "--format",
            "raw",
            "--data",
            str(POLICY_5_2_2_9),
            "--input",
            str(input_path),
            "data.cis.microsoft_365_foundations.v6_0_0.control_5_2_2_9.result.status",
        ],
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()

    assert output == "passed"
