"""Tests for the list_platforms tool: forwards operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_list_platforms_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "list_platforms")
    assert bridge.calls == [("list_platforms", None)]
