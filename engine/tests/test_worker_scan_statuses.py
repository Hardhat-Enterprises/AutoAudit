from contextlib import nullcontext
from unittest.mock import Mock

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


def test_scan_counts_match_saved_results():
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
                updated_at TEXT
            )
        """))
        session.execute(text("INSERT INTO scan (id) VALUES (42)"))
        session.execute(
            text("INSERT INTO scan_result VALUES (:id, 42, 'pending', NULL)"),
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