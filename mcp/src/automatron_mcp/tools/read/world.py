"""Connection, world and inspection tools."""

from __future__ import annotations

from typing import Any

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def automatron_ping() -> str:
    """
    Check the connection, game version and supported operations.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("ping")


@server.tool()
async def get_world() -> str:
    """
    List surfaces, sandbox surfaces, players, forces and simulation state.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("world")


@server.tool()
async def observe(
    surface: str = "nauvis",
    area: dict[str, Any] | None = None,
    position: dict[str, float] | None = None,
    radius: float = 32,
    names: list[str] | None = None,
    types: list[str] | None = None,
    statuses: list[str] | None = None,
    *,
    detailed: bool = False,
    offset: int = 0,
    limit: int = 100,
) -> str:
    """
    Read any entity prototypes in an area.

    Pagination is independent of entity type.

    area: {left_top:{x,y},right_bottom:{x,y}}. Detailed results
    include fluid, inventory, recipe, power and rail-connection
    data when supported by the entity. statuses filters by entity
    status name (e.g. "no_power"); see docs/mod/statuses.md.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("observe", locals_to_params(locals()))


@server.tool()
async def inspect_entity(
    unit_number: int | None = None,
    name: str | None = None,
    position: dict[str, float] | None = None,
    surface: str = "nauvis",
) -> str:
    """
    Inspect an entity, including inventory indices and.

    connected rails.

    No reach required.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("inspect_entity", locals_to_params(locals()))


@server.tool()
async def inspect_flow(
    unit_number: int | None = None,
    name: str | None = None,
    position: dict[str, float] | None = None,
    surface: str = "nauvis",
) -> str:
    """
    Inspect one entity's belt lanes, fluid-port connections.

    and underground-belt partner.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("inspect_flow", locals_to_params(locals()))
