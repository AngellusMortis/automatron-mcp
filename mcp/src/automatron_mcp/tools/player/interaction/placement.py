"""Player placement and preflight tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def preflight_action(
    kind: Literal["place", "pickup"],
    item: str,
    position: dict[str, float] | None = None,
    direction: int = 0,
    underground_type: Literal["input", "output"] | None = None,
    quality: str = "normal",
    count: int = 1,
    inventory: str | int | None = None,
    unit_number: int | None = None,
    name: str | None = None,
    surface: str | None = None,
    stand_position: dict[str, float] | None = None,
) -> str:
    """
    Preview a place or pickup without moving the character.

    or spending items.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("preflight_action", locals_to_params(locals()))


@server.tool()
async def place_entity(
    item: str,
    position: dict[str, float],
    direction: int = 0,
    quality: str = "normal",
    underground_type: Literal["input", "output"] | None = None,
) -> str:
    """
    Build any item.place_result prototype from the AI.

    inventory within normal reach.

    There is no entity whitelist. The engine checks collisions
    and placement rules. For complete layouts, tiles, wires
    and settings, use native blueprint plans.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("place_entity", locals_to_params(locals()))
