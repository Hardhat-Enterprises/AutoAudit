"""Read a policy result as described in docs/engine/policy-result-contract.md."""

# Message saved when the policy doesn't give one.
DEFAULT_MESSAGES = {
    "passed": "Control is compliant",
    "failed": "Control is non-compliant",
    "indeterminate": "Control could not be determined",
}
INVALID_RESULT_MESSAGE = "Policy did not return a valid status or reason"

POLICY_STATUSES = frozenset(DEFAULT_MESSAGES)
INDETERMINATE_REASONS = frozenset({"evidence_unavailable", "needs_review"})


def resolve_policy_result(result: object) -> tuple[str, str | None] | None:
    """Return the status and reason to save for a policy result, or None if
    it's invalid.

    Policies that return ``status`` use it. An indeterminate result needs a
    valid ``reason``; any other status saves a null reason. Policies that
    haven't been migrated yet fall back to ``compliant``.
    """
    if not isinstance(result, dict):
        return None

    if "status" in result:
        status = result["status"]
        if not isinstance(status, str) or status not in POLICY_STATUSES:
            return None
        if status != "indeterminate":
            return status, None
        reason = result.get("reason")
        if isinstance(reason, str) and reason in INDETERMINATE_REASONS:
            return status, reason
        return None

    compliant = result.get("compliant")
    if compliant is True:
        return "passed", None
    if compliant is False:
        return "failed", None
    return None
