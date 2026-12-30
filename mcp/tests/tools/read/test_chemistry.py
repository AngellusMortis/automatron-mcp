"""Tests for the chemistry tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import (
    ChemicalCellResult,
    ChemicalCellTestResult,
    FluidPortsResult,
)
from tests.conftest import FakeBridge, run_tool


def test_fluid_ports_forwards_recipe_and_machine() -> None:
    bridge = FakeBridge()
    assert (
        run_tool(bridge, "fluid_ports", recipe="r", machine="m") == FluidPortsResult()
    )
    assert bridge.calls == [("fluid_ports", {"recipe": "r", "machine": "m"})]


def test_compile_chemical_cell_forwards_params() -> None:
    bridge = FakeBridge()
    result = run_tool(
        bridge,
        "compile_chemical_cell",
        recipe="r",
        machine="m",
        product="p",
        rate=60,
        sinks={"heavy-oil": "convert"},
    )
    assert result == ChemicalCellResult()
    assert bridge.calls == [
        (
            "compile_chemical_cell",
            {
                "recipe": "r",
                "machine": "m",
                "product": "p",
                "rate": 60,
                "sinks": {"heavy-oil": "convert"},
            },
        )
    ]


def test_test_chemical_cell_forwards_id() -> None:
    bridge = FakeBridge()
    result = run_tool(bridge, "test_chemical_cell", cell_id=1, seconds=60.0)
    assert result == ChemicalCellTestResult()
    assert bridge.calls == [("test_chemical_cell", {"cell_id": 1, "seconds": 60})]


def test_prepare_chemical_cell_forwards_params() -> None:
    bridge = FakeBridge()
    result = run_tool(
        bridge,
        "prepare_chemical_cell",
        cell_id=1,
        trial_id=2,
        offset={"x": 1.0, "y": 2.0},
    )
    assert result == ChemicalCellResult()
    assert bridge.calls == [
        (
            "prepare_chemical_cell",
            {
                "cell_id": 1,
                "trial_id": 2,
                "seconds": 60,
                "offset": {"x": 1.0, "y": 2.0},
            },
        )
    ]
