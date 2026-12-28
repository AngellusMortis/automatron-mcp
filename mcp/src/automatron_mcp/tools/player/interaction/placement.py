"""Player placement and preflight tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import PlaceEntityResult, Position, PreflightResult


@register(scope=Scope.PLAYER)
async def preflight_action(
    kind: Literal["place", "pickup"],
    item: str,
    position: Position | None = None,
    direction: int = 0,
    underground_type: Literal["input", "output"] | None = None,
    quality: str = "normal",
    count: int = 1,
    inventory: str | int | None = None,
    unit_number: int | None = None,
    name: str | None = None,
    surface: str | None = None,
    stand_position: Position | None = None,
) -> PreflightResult:
    """
    Preview a place or pickup without moving the character.

    or spending items.

    Returns
    -------
    PreflightResult
        The tool result as a model.

    """
    return await invoke("preflight_action", locals_to_params(locals()), PreflightResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def place_entity(
    item: str,
    position: Position,
    direction: int = 0,
    quality: str = "normal",
    underground_type: Literal["input", "output"] | None = None,
) -> PlaceEntityResult:
    """
    Build any item.place_result prototype from the AI.

    inventory within normal reach.

    There is no entity whitelist. The engine checks collisions
    and placement rules. For complete layouts, tiles, wires
    and settings, use native blueprint plans.

    Returns
    -------
    PlaceEntityResult
        The tool result as a model.

    """
    return await invoke("place_entity", locals_to_params(locals()), PlaceEntityResult)  # type: ignore[return-value]
