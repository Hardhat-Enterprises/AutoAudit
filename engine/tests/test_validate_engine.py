"""Tests for fixtures that expect a status (docs/engine/policy-result-contract.md)."""

# pylint: disable=missing-function-docstring
import json
import shutil

import pytest

from scripts.validate_engine import main
from validation.fixtures import FixtureError, load_fixture

STATUS_POLICY = """package testfw.bench.v1.control_t_1

import rego.v1

default result := {"status": null, "reason": null, "message": "Unable to evaluate", "details": {}}

result := {"status": "indeterminate", "reason": "evidence_unavailable", "message": "Missing", "details": {}} if {
    not "enabled" in object.keys(input)
}

result := {"status": "passed", "reason": null, "message": "Enabled", "details": {}} if {
    input.enabled == true
}
"""

COMPLIANT_POLICY = """package testfw.bench.v1.control_t_2

import rego.v1

default result := {"compliant": false, "message": "Disabled", "details": {}}

result := {"compliant": true, "message": "Enabled", "details": {}} if {
    input.enabled == true
}
"""


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data), encoding="utf-8")


def write_fixture(fixtures_root, name, control_id, input_data, expected):
    write_json(
        fixtures_root / f"{name}.json",
        {
            "framework": "testfw",
            "benchmark": "bench",
            "version": "v1",
            "control_id": control_id,
            "scenario": name,
            "input": input_data,
            "expected": expected,
        },
    )


@pytest.fixture(name="roots")
def fixture_roots(tmp_path):
    policies_root = tmp_path / "policies"
    policy_dir = policies_root / "testfw" / "bench" / "v1"
    write_json(
        policy_dir / "metadata.json",
        {
            "controls": [
                {"control_id": "T-1", "policy_file": "t1.rego"},
                {"control_id": "T-2", "policy_file": "t2.rego"},
            ]
        },
    )
    (policy_dir / "t1.rego").write_text(STATUS_POLICY, encoding="utf-8")
    (policy_dir / "t2.rego").write_text(COMPLIANT_POLICY, encoding="utf-8")

    fixtures_root = tmp_path / "fixtures"
    write_fixture(
        fixtures_root, "indeterminate", "T-1", {},
        {"status": "indeterminate", "reason": "evidence_unavailable"},
    )
    write_fixture(fixtures_root, "passed", "T-1", {"enabled": True}, {"status": "passed"})
    write_fixture(fixtures_root, "compliant", "T-2", {"enabled": True}, {"compliant": True})
    return policies_root, fixtures_root


requires_opa = pytest.mark.skipif(shutil.which("opa") is None, reason="OPA is not on PATH")


@requires_opa
def test_status_and_compliant_fixtures_pass(roots, capsys):
    assert main(*roots) == 0
    assert "Failed:            0" in capsys.readouterr().out


@requires_opa
def test_wrong_reason_fails(roots, capsys):
    policies_root, fixtures_root = roots
    write_fixture(
        fixtures_root, "wrong_reason", "T-1", {},
        {"status": "indeterminate", "reason": "needs_review"},
    )

    assert main(policies_root, fixtures_root) == 1
    out = capsys.readouterr().out
    assert "Expected reason: needs_review" in out
    assert "Actual reason:   evidence_unavailable" in out


@requires_opa
def test_null_status_from_policy_is_an_error(roots, capsys):
    policies_root, fixtures_root = roots
    write_fixture(fixtures_root, "no_rule", "T-1", {"enabled": False}, {"status": "failed"})

    assert main(policies_root, fixtures_root) == 1
    assert "no rule matched" in capsys.readouterr().out


@pytest.mark.parametrize(
    ("expected", "error"),
    [
        ({}, "either 'status' or 'compliant'"),
        ({"status": "passed", "compliant": True}, "either 'status' or 'compliant'"),
        ({"compliant": "yes"}, "expected.compliant must be true or false"),
        ({"compliant": False, "reason": "evidence_unavailable"}, "only checked with 'status'"),
        ({"status": "pass"}, "expected 'status' must be one of"),
        ({"status": "indeterminate"}, "expected 'reason' must be one of"),
        ({"status": "passed", "reason": "needs_review"}, "expected 'reason' must be null"),
    ],
)
def test_invalid_fixture_expectation(tmp_path, expected, error):
    write_fixture(tmp_path, "bad", "T-1", {}, expected)

    with pytest.raises(FixtureError, match=error):
        load_fixture(tmp_path / "bad.json")
