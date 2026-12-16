"""Validate the result contract returned by compliance policies.

See docs/engine/policy-result-contract.md. A policy that returns ``status``
is checked against that contract. A policy that hasn't been migrated yet
returns ``compliant`` instead and is checked the old way.
"""

# Keep in step with docs/engine/policy-result-contract.md and
# engine/worker/policy_result.py. The worker package isn't imported here
# because importing it starts Celery.
POLICY_STATUSES = frozenset({"passed", "failed", "indeterminate"})
INDETERMINATE_REASONS = frozenset({"evidence_unavailable", "needs_review"})


class ResultContractError(Exception):
    """Raised when a policy result does not follow the expected contract."""


def status_error(status: object, reason: object) -> str | None:
    """Return why a status and reason break the contract, or None if they don't."""

    if not isinstance(status, str) or status not in POLICY_STATUSES:
        return f"'status' must be one of: {', '.join(sorted(POLICY_STATUSES))}"

    if status == "indeterminate":
        if not isinstance(reason, str) or reason not in INDETERMINATE_REASONS:
            return (
                "'reason' must be one of: "
                f"{', '.join(sorted(INDETERMINATE_REASONS))} "
                "when status is indeterminate"
            )
    elif reason is not None:
        return "'reason' must be null unless status is indeterminate"

    return None


def validate_result_contract(result: object) -> None:
    """
    Validate the result structure returned by an AutoAudit policy.

    Migrated policies:
        status  -> "passed", "failed" or "indeterminate"
        reason  -> required when indeterminate, null otherwise
        message -> str
        details -> dict

    Policies that haven't been migrated return ``compliant`` (bool)
    instead of ``status`` and ``reason``.
    """

    if not isinstance(result, dict):
        raise ResultContractError(
            "Policy result must be a JSON object"
        )

    if "status" in result and "compliant" in result:
        raise ResultContractError(
            "Policy result has both 'status' and 'compliant'; "
            "replace 'compliant' with 'status'"
        )

    outcome_field = "compliant" if "compliant" in result else "status"

    required_fields = {
        outcome_field,
        "message",
        "details",
    }

    missing = required_fields - result.keys()

    if missing:
        raise ResultContractError(
            "Policy result missing required field(s): "
            f"{', '.join(sorted(missing))}"
        )

    if outcome_field == "status":
        if result["status"] is None:
            raise ResultContractError(
                "Policy result field 'status' is null, so no rule matched "
                "and the default result was returned"
            )
        error = status_error(result["status"], result.get("reason"))
        if error:
            raise ResultContractError(f"Policy result field {error}")

    elif not isinstance(result["compliant"], bool):
        raise ResultContractError(
            "Policy result field 'compliant' must be a boolean"
        )

    if not isinstance(result["message"], str):
        raise ResultContractError(
            "Policy result field 'message' must be a string"
        )

    if not isinstance(result["details"], dict):
        raise ResultContractError(
            "Policy result field 'details' must be an object"
        )


def compare_result(expected: dict, result: dict) -> list[tuple[str, object, object]]:
    """Return (field, expected, actual) for each field the result gets wrong.

    A fixture that expects ``status`` is compared on ``status`` and
    ``reason``. An older fixture is compared on ``compliant``. Raises
    ResultContractError when the fixture and the policy use different
    fields, since that means one of them hasn't been migrated.
    """

    if ("status" in expected) != ("status" in result):
        if "status" in result:
            raise ResultContractError(
                "Policy returns 'status' but the fixture expects 'compliant'; "
                "update the fixture to expect 'status'"
            )
        raise ResultContractError(
            "Fixture expects 'status' but the policy returns 'compliant'; "
            "migrate the policy to return 'status'"
        )

    fields = ("status", "reason") if "status" in expected else ("compliant",)

    return [
        (field, expected.get(field), result.get(field))
        for field in fields
        if expected.get(field) != result.get(field)
    ]
