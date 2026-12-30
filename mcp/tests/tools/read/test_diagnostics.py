"""Tests for the diagnostics tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import DiagnosticsResult
from tests.conftest import FakeBridge, run_tool


def test_inspect_area_forwards() -> None:
    bridge = FakeBridge()
    result = run_tool(bridge, "inspect_area", surface="nauvis", radius=64.0, limit=20)
    assert result == DiagnosticsResult()
    assert bridge.calls == [
        (
            "inspect_area",
            {"surface": "nauvis", "position": None, "radius": 64.0, "limit": 20},
        )
    ]


def test_inspect_power_forwards() -> None:
    bridge = FakeBridge()
    assert (
        run_tool(bridge, "inspect_power", surface="nauvis", limit=20)
        == DiagnosticsResult()
    )
    assert bridge.calls == [("inspect_power", {"surface": "nauvis", "limit": 20})]


def test_list_trains_forwards() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "list_trains", surface="nauvis") == DiagnosticsResult()
    assert bridge.calls == [("list_trains", {"surface": "nauvis"})]
