"""Connection, world and inspection tools."""

from __future__ import annotations

from automatron_mcp.server import invoke, locals_to_params, server
from automatron_mcp.types import (
    Area,
    Entity,
    InspectFlowResult,
    ObserveResult,
    PingResult,
    Position,
    WorldResult,
)


@server.tool()
async def automatron_ping() -> PingResult:
    """
    Check the connection, game version and supported operations.

    Returns
    -------
    PingResult
        The tool result as a model.

    """
    return await invoke("ping", model=PingResult)  # type: ignore[return-value]


@server.tool()
async def get_world() -> WorldResult:
    """
    List surfaces, sandbox surfaces, players, forces and simulation state.

    Returns
    -------
    WorldResult
        The tool result as a model.

    """
    return await invoke("world", model=WorldResult)  # type: ignore[return-value]


@server.tool()
async def observe(
    surface: str = "nauvis",
    area: Area | None = None,
    position: Position | None = None,
    radius: float = 32,
    names: list[str] | None = None,
    types: list[str] | None = None,
    statuses: list[str] | None = None,
    *,
    detailed: bool = False,
    offset: int = 0,
    limit: int = 100,
) -> ObserveResult:
    """
    Read any entity prototypes in an area.

    Pagination is independent of entity type.

    area: {left_top:{x,y},right_bottom:{x,y}}. Detailed results
    include fluid, inventory, recipe, power and rail-connection
    data when supported by the entity. statuses filters by entity
    status name (e.g. "no_power"); see docs/mod/statuses.md.

    Returns
    -------
    ObserveResult
        The tool result as a model.

    """
    return await invoke("observe", locals_to_params(locals()), ObserveResult)  # type: ignore[return-value]


@server.tool()
async def inspect_entity(
    unit_number: int | None = None,
    name: str | None = None,
    position: Position | None = None,
    surface: str = "nauvis",
) -> Entity:
    """
    Inspect an entity, including inventory indices and.

    connected rails.

    No reach required.

    Returns
    -------
    Entity
        The tool result as a model.

    """
    return await invoke("inspect_entity", locals_to_params(locals()), Entity)  # type: ignore[return-value]


@server.tool()
async def inspect_flow(
    unit_number: int | None = None,
    name: str | None = None,
    position: Position | None = None,
    surface: str = "nauvis",
) -> InspectFlowResult:
    """
    Inspect one entity's belt lanes, fluid-port connections.

    and underground-belt partner.

    Returns
    -------
    InspectFlowResult
        The tool result as a model.

    """
    return await invoke("inspect_flow", locals_to_params(locals()), InspectFlowResult)  # type: ignore[return-value]
