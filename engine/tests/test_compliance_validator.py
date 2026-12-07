"""Tests for compliance policy result contract validation."""

# pylint: disable=missing-function-docstring
import pytest

from validation.validator import (
    ResultContractError,
    compare_result,
    validate_result_contract,
)


def test_valid_result_contract():
    result = {
        "compliant": True,
        "message": "Control passed",
        "details": {},
    }

    validate_result_contract(result)


def test_result_must_be_object():
    with pytest.raises(
        ResultContractError,
        match="Policy result must be a JSON object",
    ):
        validate_result_contract([])


def test_missing_required_field():
    result = {
        "compliant": True,
        "details": {},
    }

    with pytest.raises(
        ResultContractError,
        match="missing required field",
    ):
        validate_result_contract(result)


def test_compliant_must_be_boolean():
    result = {
        "compliant": "yes",
        "message": "Control passed",
        "details": {},
    }

    with pytest.raises(
        ResultContractError,
        match="'compliant' must be a boolean",
    ):
        validate_result_contract(result)


def test_message_must_be_string():
    result = {
        "compliant": True,
        "message": 123,
        "details": {},
    }

    with pytest.raises(
        ResultContractError,
        match="'message' must be a string",
    ):
        validate_result_contract(result)


def test_details_must_be_object():
    result = {
        "compliant": True,
        "message": "Control passed",
        "details": [],
    }

    with pytest.raises(
        ResultContractError,
        match="'details' must be an object",
    ):
        validate_result_contract(result)


def test_additional_fields_are_allowed():
    result = {
        "compliant": True,
        "message": "Control passed",
        "details": {},
        "extra_evidence": "allowed",
    }

    validate_result_contract(result)


@pytest.mark.parametrize(
    ("status", "reason"),
    [
        ("passed", None),
        ("failed", None),
        ("indeterminate", "evidence_unavailable"),
        ("indeterminate", "needs_review"),
    ],
)
def test_valid_status_result(status, reason):
    validate_result_contract(
        {"status": status, "reason": reason, "message": "m", "details": {}}
    )


def test_reason_can_be_left_out_when_not_indeterminate():
    validate_result_contract({"status": "passed", "message": "m", "details": {}})


@pytest.mark.parametrize(
    ("result", "error"),
    [
        ({"status": None, "reason": None}, "no rule matched"),
        ({"status": "pass", "reason": None}, "'status' must be one of"),
        ({"status": ["passed"], "reason": None}, "'status' must be one of"),
        ({"status": "indeterminate", "reason": None}, "'reason' must be one of"),
        ({"status": "indeterminate", "reason": "unknown"}, "'reason' must be one of"),
        ({"status": "failed", "reason": "needs_review"}, "'reason' must be null"),
        ({"status": "passed", "compliant": True}, "both 'status' and 'compliant'"),
        ({}, "missing required field.*: status$"),
    ],
)
def test_invalid_status_result(result, error):
    with pytest.raises(ResultContractError, match=error):
        validate_result_contract({"message": "m", "details": {}, **result})


@pytest.mark.parametrize(
    ("expected", "result", "mismatches"),
    [
        ({"compliant": True}, {"compliant": True}, []),
        ({"compliant": True}, {"compliant": False}, [("compliant", True, False)]),
        ({"status": "passed"}, {"status": "passed", "reason": None}, []),
        (
            {"status": "indeterminate", "reason": "needs_review"},
            {"status": "indeterminate", "reason": "evidence_unavailable"},
            [("reason", "needs_review", "evidence_unavailable")],
        ),
    ],
)
def test_compare_result(expected, result, mismatches):
    assert compare_result(expected, result) == mismatches


@pytest.mark.parametrize(
    ("expected", "result", "error"),
    [
        ({"compliant": True}, {"status": "passed", "reason": None}, "update the fixture"),
        ({"status": "passed"}, {"compliant": True}, "migrate the policy"),
    ],
)
def test_compare_result_rejects_unmigrated_side(expected, result, error):
    with pytest.raises(ResultContractError, match=error):
        compare_result(expected, result)
