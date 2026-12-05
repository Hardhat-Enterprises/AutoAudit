"""Read a policy result as described in docs/engine/policy-result-contract.md."""

# Message saved when the policy doesn't give one.
DEFAULT_MESSAGES = {
    "passed": "Control is compliant",
    "failed": "Control is non-compliant",
    "indeterminate": "Control could not be determined",
}
INVALID_RESULT_MESSAGE = "Policy did not return a valid status"

POLICY_STATUSES = frozenset(DEFAULT_MESSAGES)


def resolve_policy_status(result: object) -> str | None:
    """Return the status to save for a policy result, or None if it's invalid.

    Policies that return ``status`` use it. Policies that haven't been migrated
    yet fall back to ``compliant``. ``reason`` isn't read yet.
    """
    if not isinstance(result, dict):
        return None

    if "status" in result:
        status = result["status"]
        if isinstance(status, str) and status in POLICY_STATUSES:
            return status
        return None

    compliant = result.get("compliant")
    if compliant is True:
        return "passed"
    if compliant is False:
        return "failed"
    return None
