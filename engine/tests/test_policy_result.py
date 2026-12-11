"""Tests for reading policy results (docs/engine/policy-result-contract.md)."""

import pytest

from validation import validator
from worker.policy_result import (
    INDETERMINATE_REASONS,
    POLICY_STATUSES,
    resolve_policy_result,
)


@pytest.mark.parametrize(
    ("result", "expected"),
    [
        ({"status": "passed", "reason": None}, ("passed", None)),
        ({"status": "failed", "reason": None}, ("failed", None)),
        (
            {"status": "indeterminate", "reason": "evidence_unavailable"},
            ("indeterminate", "evidence_unavailable"),
        ),
        (
            {"status": "indeterminate", "reason": "needs_review"},
            ("indeterminate", "needs_review"),
        ),
        # indeterminate needs a valid reason
        ({"status": "indeterminate"}, None),
        ({"status": "indeterminate", "reason": None}, None),
        ({"status": "indeterminate", "reason": "unknown"}, None),
        # a reason is only saved for indeterminate
        ({"status": "passed", "reason": "needs_review"}, ("passed", None)),
        # status wins over compliant once a policy has migrated
        ({"status": "failed", "compliant": True}, ("failed", None)),
        # no rule matched, so the default null status comes back
        ({"status": None, "reason": None, "compliant": True}, None),
        ({"status": "pass"}, None),
        ({"status": "skipped"}, None),
        ({"status": ["passed"]}, None),
        # policies that haven't migrated yet
        ({"compliant": True}, ("passed", None)),
        ({"compliant": False}, ("failed", None)),
        ({"compliant": None}, None),
        ({"compliant": "true"}, None),
        # OPA returns {} when the policy has no result rule
        ({}, None),
        (None, None),
    ],
)
def test_resolve_policy_result(result, expected):
    assert resolve_policy_result(result) == expected


def test_statuses_and_reasons_match_the_fixture_validator():
    """The worker and the fixture validator must accept the same statuses
    and reasons.

    They keep separate copies because the validator can't import the worker
    package, which starts Celery.
    """
    assert POLICY_STATUSES == validator.POLICY_STATUSES
    assert INDETERMINATE_REASONS == validator.INDETERMINATE_REASONS
