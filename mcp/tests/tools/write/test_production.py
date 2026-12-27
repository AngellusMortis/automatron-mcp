"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_research_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "research")
    assert bridge.calls == [("research", {"start": None, "force": "player"})]
