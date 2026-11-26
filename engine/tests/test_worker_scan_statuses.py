from contextlib import nullcontext
from unittest.mock import Mock

import pytest

from worker import tasks


@pytest.mark.parametrize(
    ("automation_status", "expected_status"),
    [
        ("manual", "not_assessable"),
        ("blocked", "skipped"),
        ("deferred", "skipped"),
    ],
)
def test_run_scan_maps_non_ready_controls(
    monkeypatch, automation_status, expected_status
):
    session = Mock()
    monkeypatch.setattr(tasks, "get_db_session", lambda: nullcontext(session))
    monkeypatch.setattr(
        tasks,
        "get_scan",
        Mock(
            return_value={
                "framework": "cis",
                "benchmark": "microsoft-365-foundations",
                "version": "v6.0.0",
                "tenant_id": None,
                "client_id": None,
                "client_secret": None,
            }
        ),
    )
    monkeypatch.setattr(
        tasks, "get_pending_scan_results",
        Mock(return_value=[{"id": 1, "control_id": "test-control"}]),
    )
    monkeypatch.setattr(
        tasks,
        "load_metadata",
        Mock(
            return_value={
                "controls": [
                    {
                        "control_id": "test-control",
                        "automation_status": automation_status,
                    }
                ]
            }
        ),
    )
    monkeypatch.setattr(tasks, "update_scan_status", Mock())
    monkeypatch.setattr(tasks, "finalize_scan_if_complete", Mock(return_value=True))

    save_result = Mock()
    count_not_assessable = Mock()
    count_skipped = Mock()
    dispatch = Mock()
    monkeypatch.setattr(tasks, "update_scan_result", save_result)
    monkeypatch.setattr(
        tasks, "increment_scan_not_assessable_count", count_not_assessable
    )
    monkeypatch.setattr(tasks, "increment_scan_skipped_count", count_skipped)
    monkeypatch.setattr(tasks.evaluate_control, "delay", dispatch)

    tasks.run_scan.run(42)

    save_result.assert_called_once()
    assert save_result.call_args.kwargs["status"] == expected_status
    dispatch.assert_not_called()

    if expected_status == "not_assessable":
        count_not_assessable.assert_called_once_with(session, 42)
        count_skipped.assert_not_called()
    else:
        count_skipped.assert_called_once_with(session, 42)
        count_not_assessable.assert_not_called()