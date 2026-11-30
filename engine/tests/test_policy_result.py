"""Tests for reading policy results (docs/engine/policy-result-contract.md)."""

import pytest

from worker.policy_result import resolve_policy_status


@pytest.mark.parametrize(
    ("result", "expected"),
    [
        ({"status": "passed", "reason": None}, "passed"),
        ({"status": "failed", "reason": None}, "failed"),
        ({"status": "indeterminate", "reason": "evidence_unavailable"}, "indeterminate"),
        # status wins over compliant once a policy has migrated
        ({"status": "failed", "compliant": True}, "failed"),
        # no rule matched, so the default null status comes back
        ({"status": None, "reason": None, "compliant": True}, None),
        ({"status": "pass"}, None),
        ({"status": "skipped"}, None),
        ({"status": ["passed"]}, None),
        # policies that haven't migrated yet
        ({"compliant": True}, "passed"),
        ({"compliant": False}, "failed"),
        ({"compliant": None}, None),
        ({"compliant": "true"}, None),
        # OPA returns {} when the policy has no result rule
        ({}, None),
        (None, None),
    ],
)
def test_resolve_policy_status(result, expected):
    assert resolve_policy_status(result) == expected
