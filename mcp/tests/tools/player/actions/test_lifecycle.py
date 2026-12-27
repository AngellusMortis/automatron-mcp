"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_get_action_status_forwards_action_id() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_action_status", action_id="a-1")
    assert bridge.calls == [("action_status", {"action_id": "a-1"})]


def test_cancel_action_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "cancel_action")
    assert bridge.calls == [("cancel_action", None)]
