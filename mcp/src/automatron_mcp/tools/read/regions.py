"""Region tools: named areas, world memory and production lines."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    ProductionLineResult,
    RegionResult,
    WorldMemoryResult,
    WorldOverviewResult,
)


@register(scope=Scope.READ)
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


@register(scope=Scope.READ)
async def world_memory(
    key: str | None = None, value: str | float | None = None
) -> WorldMemoryResult:
    """
    Read or write the world memory key/value store.

    With no key, return the whole store. With a key and no value,
    read it. With both, write it.

    Returns
    -------
    WorldMemoryResult
        The store, or the one entry.

    """
    return await invoke("world_memory", locals_to_params(locals()), WorldMemoryResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def world_overview() -> WorldOverviewResult:
    """
    List registered regions and the event counter.

    Returns
    -------
    WorldOverviewResult
        The overview.

    """
    return await invoke(
        "world_overview", locals_to_params(locals()), WorldOverviewResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def region_scan(name: str, surface: str | None = None) -> RegionResult:
    """
    Scan a registered region: entity counts and target production.

    Returns
    -------
    RegionResult
        The scan.

    """
    return await invoke("region_scan", locals_to_params(locals()), RegionResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def events_since(after: int = 0) -> WorldOverviewResult:
    """
    List recorded events with an id greater than ``after``.

    Returns
    -------
    WorldOverviewResult
        The events.

    """
    return await invoke("events_since", locals_to_params(locals()), WorldOverviewResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def trace_shortage(region: str, recipe: str) -> RegionResult:
    """
    Trace a shortage in a region: clues from the recipe's state.

    Returns
    -------
    RegionResult
        The clues.

    """
    return await invoke("trace_shortage", locals_to_params(locals()), RegionResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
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


@register(scope=Scope.READ)
async def regional_route(
    route_start: dict[str, float], route_end: dict[str, float], exit_direction: int = 4
) -> RegionResult:
    """
    Route between two points: distance and exit direction.

    Returns
    -------
    RegionResult
        The route.

    """
    return await invoke("regional_route", locals_to_params(locals()), RegionResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def simulate_line(line_id: int, seconds: float = 60) -> ProductionLineResult:
    """
    Simulate a compiled production line for ``seconds``.

    Returns
    -------
    ProductionLineResult
        The trial record.

    """
    return await invoke(
        "simulate_line", locals_to_params(locals()), ProductionLineResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def prepare_validated_line(
    line_id: int, trial_id: int, offset: dict[str, float] | None = None
) -> ProductionLineResult:
    """
    Prepare a validated production line for placement.

    Returns
    -------
    ProductionLineResult
        The validated line.

    """
    return await invoke(
        "prepare_validated_line", locals_to_params(locals()), ProductionLineResult
    )  # type: ignore[return-value]
