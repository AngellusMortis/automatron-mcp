"""Region write tools: register regions and write world memory."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import ProductionLineResult, RegionResult, WorldMemoryResult


@register(scope=Scope.WRITE)
async def register_region(
    name: str,
    area: list[float],
    targets: dict[str, float] | None = None,
    surface: str | None = None,
) -> RegionResult:
    """
    Register a named region with an area and production targets.

    Returns
    -------
    RegionResult
        The stored region.

    """
    return await invoke("register_region", locals_to_params(locals()), RegionResult)  # type: ignore[return-value]


@register(scope=Scope.WRITE)
async def write_memory(key: str, value: str | float) -> WorldMemoryResult:
    """
    Write one entry in the world memory key/value store.

    Returns
    -------
    WorldMemoryResult
        The entry just written.

    """
    return await invoke("write_memory", locals_to_params(locals()), WorldMemoryResult)  # type: ignore[return-value]


@register(scope=Scope.WRITE)
async def compile_production_line(
    recipe: str, plan_id: int = 0
) -> ProductionLineResult:
    """
    Compile a production line record for a recipe.

    Returns
    -------
    ProductionLineResult
        The line record.

    """
    return await invoke(
        "compile_production_line", locals_to_params(locals()), ProductionLineResult
    )  # type: ignore[return-value]
