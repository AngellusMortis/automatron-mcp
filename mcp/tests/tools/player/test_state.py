"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_get_agent_status_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_agent_status")
    assert bridge.calls == [("agent_status", None)]


def test_respawn_agent_forwards_empty_params() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "respawn_agent")
    assert bridge.calls == [("respawn_agent", {})]
