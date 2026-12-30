"""Chemistry tools: fluid ports and chemical cells."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    ChemicalCellResult,
    ChemicalCellTestResult,
    FluidPortsResult,
)


@register(scope=Scope.READ)
async def fluid_ports(recipe: str, machine: str) -> FluidPortsResult:
    """
    Read a recipe's fluid inputs and outputs and a machine's ports.

    Returns
    -------
    FluidPortsResult
        Fluid inputs, outputs and fluidbox connections.

    """
    return await invoke("fluid_ports", locals_to_params(locals()), FluidPortsResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def compile_chemical_cell(
    recipe: str,
    machine: str,
    product: str,
    rate: float = 60,
    sinks: dict[str, str] | None = None,
) -> ChemicalCellResult:
    """
    Compile a rate-sized chemical cell for a fluid recipe.

    Returns the cell record: machine count and byproduct sinks.

    Returns
    -------
    ChemicalCellResult
        The compiled cell.

    """
    return await invoke(
        "compile_chemical_cell", locals_to_params(locals()), ChemicalCellResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def test_chemical_cell(cell_id: int, seconds: float) -> ChemicalCellTestResult:
    """
    Test a compiled chemical cell for unlocked recipes and sinks.

    Returns
    -------
    ChemicalCellTestResult
        Whether the cell passes, and any issues.

    """
    return await invoke(
        "test_chemical_cell", locals_to_params(locals()), ChemicalCellTestResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def prepare_chemical_cell(
    cell_id: int,
    trial_id: int = 0,
    seconds: float = 60,
    offset: dict[str, float] | None = None,
) -> ChemicalCellResult:
    """
    Prepare a tested chemical cell for placement.

    Returns the cell's placements; fails if the cell fails its test.

    Returns
    -------
    ChemicalCellResult
        The placements.

    """
    return await invoke(
        "prepare_chemical_cell", locals_to_params(locals()), ChemicalCellResult
    )  # type: ignore[return-value]
