"""Tests for the chemistry write tool: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import ChemicalCellResult
from tests.conftest import FakeBridge, run_tool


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
