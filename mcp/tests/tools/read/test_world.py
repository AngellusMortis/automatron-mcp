"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import PingResult
from tests.conftest import FakeBridge, run_tool


def test_automatron_ping_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "automatron_ping") == PingResult()
    assert bridge.calls == [("ping", None)]


def test_get_world_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_world")
    assert bridge.calls == [("world", None)]


def test_observe_defaults() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "observe")
    assert bridge.calls == [
        (
            "observe",
            {
                "surface": "nauvis",
                "area": None,
                "position": None,
                "radius": 32,
                "names": None,
                "types": None,
                "statuses": None,
                "detailed": False,
                "compact": False,
                "offset": 0,
                "limit": 100,
            },
        )
    ]


def test_observe_statuses_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "observe", statuses=["no_power", "no_ingredients"])
    assert bridge.calls == [
        (
            "observe",
            {
                "surface": "nauvis",
                "area": None,
                "position": None,
                "radius": 32,
                "names": None,
                "types": None,
                "statuses": ["no_power", "no_ingredients"],
                "detailed": False,
                "compact": False,
                "offset": 0,
                "limit": 100,
            },
        )
    ]


def test_inspect_entity_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_entity", unit_number=42)
    assert bridge.calls == [
        (
            "inspect_entity",
            {"unit_number": 42, "name": None, "position": None, "surface": "nauvis"},
        )
    ]


def test_inspect_flow_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_flow", unit_number=3)
    assert bridge.calls == [
        (
            "inspect_flow",
            {"unit_number": 3, "name": None, "position": None, "surface": "nauvis"},
        )
    ]
