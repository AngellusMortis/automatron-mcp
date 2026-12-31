"""Connection, world and inspection tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    Area,
    Entity,
    InspectFlowResult,
    ObserveResult,
    Position,
    WorldResult,
)


@register(scope=Scope.READ)
async def get_world() -> WorldResult:
    """
    List surfaces, sandbox surfaces, players, forces and simulation state.

    Returns
    -------
    WorldResult
        The tool result as a model.

    """
    return await invoke("world", model=WorldResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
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
    compact: bool = False,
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
    compact returns groups of [x, y] positions by name instead of
    full entity records, for large-scale scans; drill in without
    it for force, direction, quality, status and detailed data.

    Returns
    -------
    ObserveResult
        The tool result as a model.

    """
    return await invoke("observe", locals_to_params(locals()), ObserveResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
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


@register(scope=Scope.READ)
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
