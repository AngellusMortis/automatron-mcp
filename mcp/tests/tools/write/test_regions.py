"""Tests for the region write tool: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import (
    ProductionLineResult,
    RegionResult,
    WorldMemoryResult,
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


def test_write_memory_forwards_key_and_value() -> None:
    bridge = FakeBridge()
    assert (
        run_tool(bridge, "write_memory", key="note", value="done")
        == WorldMemoryResult()
    )
    assert bridge.calls == [("write_memory", {"key": "note", "value": "done"})]


def test_compile_production_line_forwards_params() -> None:
    bridge = FakeBridge()
    result = run_tool(
        bridge, "compile_production_line", recipe="iron-gear-wheel", plan_id=1
    )
    assert result == ProductionLineResult()
    assert bridge.calls == [
        ("compile_production_line", {"recipe": "iron-gear-wheel", "plan_id": 1})
    ]
