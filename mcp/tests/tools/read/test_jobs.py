"""Tests for the blueprint job read tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_inspect_job_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_job", job_id=1)
    assert bridge.calls == [("inspect_job", {"job_id": 1})]


def test_factory_history_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "factory_history")
    assert bridge.calls == [("factory_history", {"force": None, "limit": 20})]
