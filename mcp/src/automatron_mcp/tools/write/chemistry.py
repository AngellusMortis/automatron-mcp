"""Chemistry write tools: compile chemical cells."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import ChemicalCellResult


@register(scope=Scope.WRITE)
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
