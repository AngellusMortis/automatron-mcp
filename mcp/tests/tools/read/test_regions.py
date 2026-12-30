"""Tests for the region tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import (
    ProductionLineResult,
    RegionResult,
    WorldMemoryResult,
    WorldOverviewResult,
)
from tests.conftest import FakeBridge, run_tool


def test_register_region_forwards_params() -> None:
    bridge = FakeBridge()
    result = run_tool(
        bridge,
        "register_region",
        name="gears",
        area=[0.0, 0.0, 32.0, 32.0],
        targets={"iron-gear-wheel": 60},
    )
    assert result == RegionResult()
    assert bridge.calls == [
        (
            "register_region",
            {
                "name": "gears",
                "area": [0.0, 0.0, 32.0, 32.0],
                "targets": {"iron-gear-wheel": 60},
                "surface": None,
            },
        )
    ]


def test_world_memory_forwards_key_and_value() -> None:
    bridge = FakeBridge()
    assert (
        run_tool(bridge, "world_memory", key="note", value="done")
        == WorldMemoryResult()
    )
    assert bridge.calls == [("world_memory", {"key": "note", "value": "done"})]


def test_world_overview_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "world_overview") == WorldOverviewResult()
    assert bridge.calls == [("world_overview", {})]


def test_region_scan_forwards_name() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "region_scan", name="gears") == RegionResult()
    assert bridge.calls == [("region_scan", {"name": "gears", "surface": None})]


def test_events_since_forwards_after() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "events_since", after=3) == WorldOverviewResult()
    assert bridge.calls == [("events_since", {"after": 3})]


def test_trace_shortage_forwards_params() -> None:
    bridge = FakeBridge()
    assert (
        run_tool(bridge, "trace_shortage", region="gears", recipe="iron-plate")
        == RegionResult()
    )
    assert bridge.calls == [
        ("trace_shortage", {"region": "gears", "recipe": "iron-plate"})
    ]


def test_compile_production_line_forwards_params() -> None:
    bridge = FakeBridge()
    result = run_tool(
        bridge, "compile_production_line", recipe="iron-gear-wheel", plan_id=1
    )
    assert result == ProductionLineResult()
    assert bridge.calls == [
        ("compile_production_line", {"recipe": "iron-gear-wheel", "plan_id": 1})
    ]


def test_regional_route_forwards_points() -> None:
    bridge = FakeBridge()
    result = run_tool(
        bridge,
        "regional_route",
        route_start={"x": 0.0, "y": 0.0},
        route_end={"x": 3.0, "y": 4.0},
    )
    assert result == RegionResult()
    assert bridge.calls == [
        (
            "regional_route",
            {
                "route_start": {"x": 0.0, "y": 0.0},
                "route_end": {"x": 3.0, "y": 4.0},
                "exit_direction": 4,
            },
        )
    ]


def test_simulate_line_forwards_params() -> None:
    bridge = FakeBridge()
    assert (
        run_tool(bridge, "simulate_line", line_id=1, seconds=60)
        == ProductionLineResult()
    )
    assert bridge.calls == [("simulate_line", {"line_id": 1, "seconds": 60})]


def test_prepare_validated_line_forwards_params() -> None:
    bridge = FakeBridge()
    result = run_tool(bridge, "prepare_validated_line", line_id=1, trial_id=2)
    assert result == ProductionLineResult()
    assert bridge.calls == [
        ("prepare_validated_line", {"line_id": 1, "trial_id": 2, "offset": None})
    ]
