"""Tests for worker scan statuses, counters, and compliance scores."""

from contextlib import nullcontext
from decimal import Decimal
from unittest.mock import AsyncMock, Mock

import pytest

from sqlalchemy import create_engine, text
from sqlalchemy.orm import Session

from worker import db, tasks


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
    """Check result statuses and counters for non-ready controls."""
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
    count_result = Mock()
    dispatch = Mock()
    monkeypatch.setattr(tasks, "update_scan_result", save_result)
    monkeypatch.setattr(tasks, "increment_scan_count", count_result)
    monkeypatch.setattr(tasks.evaluate_control, "delay", dispatch)

    tasks.run_scan.run(42)

    save_result.assert_called_once()
    assert save_result.call_args.args == (session,)
    assert save_result.call_args.kwargs["status"] == expected_status
    count_result.assert_called_once_with(session, 42, expected_status)
    dispatch.assert_not_called()


@pytest.mark.parametrize(
    ("policy_result", "expected_status", "expected_reason", "expected_message"),
    [
        ({"status": "passed", "message": "OK"}, "passed", None, "OK"),
        ({"status": "failed"}, "failed", None, "Control is non-compliant"),
        (
            {"status": "indeterminate", "reason": "needs_review", "message": "Check"},
            "indeterminate",
            "needs_review",
            "Check",
        ),
        (
            {"status": "indeterminate", "reason": "evidence_unavailable"},
            "indeterminate",
            "evidence_unavailable",
            "Control could not be determined",
        ),
        (
            {"status": "indeterminate", "message": "No data"},
            "error",
            None,
            "Policy did not return a valid status or reason. Policy message: No data",
        ),
        ({"compliant": True}, "passed", None, "Control is compliant"),
        (
            {"status": None, "message": "Unable to evaluate"},
            "error",
            None,
            "Policy did not return a valid status or reason. Policy message: Unable to evaluate",
        ),
        ({}, "error", None, "Policy did not return a valid status or reason"),
    ],
)
def test_evaluate_control_saves_policy_status(
    monkeypatch, policy_result, expected_status, expected_reason, expected_message
):
    """Check the saved status, reason, message and counter for each policy result."""
    session = Mock()
    monkeypatch.setattr(tasks, "get_db_session", lambda: nullcontext(session))
    monkeypatch.setattr(
        tasks, "_evaluate_control_async", AsyncMock(return_value=policy_result)
    )
    monkeypatch.setattr(tasks, "finalize_scan_if_complete", Mock(return_value=False))
    save_result = Mock()
    count_result = Mock()
    monkeypatch.setattr(tasks, "update_scan_result", save_result)
    monkeypatch.setattr(tasks, "increment_scan_count", count_result)

    returned = tasks.evaluate_control.run(
        42, 7, {"control_id": "1.1.1"}, {}, "cis", "microsoft-365-foundations", "v6.0.0"
    )

    assert save_result.call_args.kwargs["result_id"] == 7
    assert save_result.call_args.kwargs["status"] == expected_status
    assert save_result.call_args.kwargs.get("reason") == expected_reason
    assert save_result.call_args.kwargs["message"] == expected_message
    count_result.assert_called_once_with(session, 42, expected_status)
    assert returned["status"] == expected_status


def test_scan_counts_match_saved_results():
    """Check that scan counters match the saved results."""
    engine = create_engine("sqlite://")
    statuses = (
        "passed", "failed", "error", "skipped",
        "indeterminate", "not_assessable", "not_assessable",
    )

    with Session(engine) as session:
        # Provide the timestamp function used by the PostgreSQL result update.
        connection = session.connection().connection.driver_connection
        connection.create_function("now", 0, lambda: "2026-01-01 00:00:00")
        session.execute(text("""
            CREATE TABLE scan (
                id INTEGER PRIMARY KEY,
                passed_count INTEGER NOT NULL DEFAULT 0,
                failed_count INTEGER NOT NULL DEFAULT 0,
                error_count INTEGER NOT NULL DEFAULT 0,
                skipped_count INTEGER NOT NULL DEFAULT 0,
                indeterminate_count INTEGER NOT NULL DEFAULT 0,
                not_assessable_count INTEGER NOT NULL DEFAULT 0
            )
        """))
        session.execute(text("""
            CREATE TABLE scan_result (
                id INTEGER PRIMARY KEY,
                scan_id INTEGER NOT NULL,
                status TEXT NOT NULL,
                reason TEXT,
                updated_at TEXT
            )
        """))
        session.execute(text("INSERT INTO scan (id) VALUES (42)"))
        session.execute(
            text("INSERT INTO scan_result VALUES (:id, 42, 'pending', NULL, NULL)"),
            [{"id": result_id} for result_id in range(1, len(statuses) + 1)],
        )

        for result_id, status in enumerate(statuses, start=1):
            db.update_scan_result(session, result_id, status)
            db.increment_scan_count(session, 42, status)
        session.commit()

        totals = session.execute(text("SELECT * FROM scan WHERE id = 42")).mappings().one()
        breakdown = dict(session.execute(text("""
            SELECT status, COUNT(*)
            FROM scan_result
            WHERE scan_id = 42
            GROUP BY status
        """)).tuples().all())

        assert set(breakdown) == set(statuses)
        assert {status: totals[f"{status}_count"] for status in breakdown} == breakdown

def test_run_scan_with_no_pending_controls_sets_null_score(monkeypatch):
    """Check that a scan with no pending controls stores a null score."""
    session = Mock()
    update_status = Mock()
    monkeypatch.setattr(tasks, "get_db_session", lambda: nullcontext(session))
    monkeypatch.setattr(tasks, "get_scan", Mock(return_value={"id": 42}))
    monkeypatch.setattr(tasks, "get_pending_scan_results", Mock(return_value=[]))
    monkeypatch.setattr(tasks, "update_scan_status", update_status)

    result = tasks.run_scan.run(42)

    assert result["status"] == "completed"
    assert update_status.call_args.kwargs["status"] == "completed"
    assert update_status.call_args.kwargs["compliance_score"] is None


@pytest.mark.parametrize(
    ("passed", "failed", "expected_score"),
    [
        (0, 0, None),
        (2, 1, Decimal("66.67")),
        (0, 3, Decimal("0.00")),
    ],
)
def test_finalize_scan_writes_compliance_score(passed, failed, expected_score):
    """Check null, rounded, and zero scores when a scan finishes."""
    session = Mock()
    pending_results = Mock()
    pending_results.scalar.return_value = 0
    scan_result = Mock()
    scan_result.fetchone.return_value = Mock(
        status="running", passed_count=passed, failed_count=failed
    )
    session.execute.side_effect = [pending_results, scan_result, Mock()]

    assert db.finalize_scan_if_complete(session, 42) is True
    assert session.execute.call_args.args[1] == {
        "scan_id": 42,
        "compliance_score": expected_score,
    }


def test_update_scan_status_clears_score_only_when_requested():
    """Check that an explicit null clears the saved score."""
    engine = create_engine("sqlite://")
    with Session(engine) as session:
        session.execute(text("""
            CREATE TABLE scan (
                id INTEGER PRIMARY KEY,
                status TEXT NOT NULL,
                compliance_score NUMERIC
            )
        """))
        session.execute(text("INSERT INTO scan VALUES (42, 'pending', 75)"))

        read_score = text("SELECT compliance_score FROM scan WHERE id = 42")

        db.update_scan_status(session, 42, status="running")
        assert session.execute(read_score).scalar_one() == 75

        db.update_scan_status(session, 42, status="completed", compliance_score=None)
        assert session.execute(read_score).scalar_one() is None
