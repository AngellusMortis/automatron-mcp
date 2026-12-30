"""Diagnostics tools: worst-first read operations."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import DiagnosticsResult, Position


@register(scope=Scope.READ)
async def inspect_area(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Diagnose an area: problem entities plus power, worst first.

    Returns
    -------
    DiagnosticsResult
        Problems and the power summary for the area.

    """
    return await invoke("inspect_area", locals_to_params(locals()), DiagnosticsResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_power(
    surface: str = "nauvis",
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report electric networks, worst first.

    Starved networks first, then lowest accumulator charge. Includes
    production/consumption in kW and the biggest producers and consumers.

    Returns
    -------
    DiagnosticsResult
        Networks and starved machines.

    """
    return await invoke("inspect_power", locals_to_params(locals()), DiagnosticsResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def base_power_overview(
    surface: str = "nauvis",
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Alias of ``inspect_power`` returning the same worst-first networks.

    Returns
    -------
    DiagnosticsResult
        Networks and starved machines.

    """
    return await invoke(
        "base_power_overview", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_threats(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report enemy nests, worms and demolishers, nearest first.

    Includes counts, distance, compass direction and ``[gps]`` for each
    nearest threat.

    Returns
    -------
    DiagnosticsResult
        Counts and nearest threats.

    """
    return await invoke(
        "inspect_threats", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_pollution(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report smoke, spores, polluted chunks and polluters, worst first.

    Returns
    -------
    DiagnosticsResult
        Chunks and polluters sorted by pollution/emissions.

    """
    return await invoke(
        "inspect_pollution", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_defenses(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report turrets, walls, gates, mines and radars, worst problems first.

    Returns
    -------
    DiagnosticsResult
        Defense entries sorted by damage, empty ammo and no-power status.

    """
    return await invoke(
        "inspect_defenses", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def base_defenses_overview(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Alias of ``inspect_defenses`` returning the same worst-first defenses.

    Returns
    -------
    DiagnosticsResult
        Defense entries sorted by damage, empty ammo and no-power status.

    """
    return await invoke(
        "base_defenses_overview", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def logistic_networks(
    surface: str = "nauvis",
    item: str | None = None,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report roboport networks: robots, charging queues and biggest stocks.

    Returns
    -------
    DiagnosticsResult
        Networks sorted by total robots, plus ``item_across`` when ``item``
        is given.

    """
    return await invoke(
        "logistic_networks", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_transport(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report belts, inserters and pipes, stuck inserters first.

    Returns
    -------
    DiagnosticsResult
        Stuck inserters, other inserters, belt items and pipe fluids.

    """
    return await invoke(
        "inspect_transport", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_resources(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Report resource patches, largest first, with ``[gps]`` centres.

    Returns
    -------
    DiagnosticsResult
        Patches sorted by amount.

    """
    return await invoke(
        "inspect_resources", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def base_resources_overview(
    surface: str = "nauvis",
    position: Position | None = None,
    radius: float = 64,
    limit: int = 20,
) -> DiagnosticsResult:
    """
    Alias of ``inspect_resources`` returning the same largest-first patches.

    Returns
    -------
    DiagnosticsResult
        Patches sorted by amount.

    """
    return await invoke(
        "base_resources_overview", locals_to_params(locals()), DiagnosticsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def list_trains(surface: str = "nauvis") -> DiagnosticsResult:
    """
    List trains, problem trains first.

    No path, destination full, no schedule and long waits rank first.

    Returns
    -------
    DiagnosticsResult
        Trains sorted by problem count and wait time.

    """
    return await invoke("list_trains", locals_to_params(locals()), DiagnosticsResult)  # type: ignore[return-value]
