"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_inspect_plan_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_plan", plan_id="plan-1")
    assert bridge.calls == [("plan_inspect", {"plan_id": "plan-1"})]


def test_preview_plan_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "preview_plan", plan_id="plan-1")
    assert bridge.calls == [("plan_preview", {"plan_id": "plan-1", "seconds": 60})]
