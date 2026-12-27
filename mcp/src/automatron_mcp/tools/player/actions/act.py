"""Player action tools that start an action."""

from __future__ import annotations

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def move_to(
    x: float,
    y: float,
    surface: str | None = None,
    within: float = 0.5,
    timeout_seconds: float = 120,
) -> str:
    """
    Walk with the engine pathfinder. Returns an action ID.

    Never teleports.

    Returns
    -------
    str
        The tool result as JSON.

    """
    timeout = timeout_seconds
    return await invoke("move_to", locals_to_params(locals()))


@server.tool()
async def craft(recipe: str, count: int = 1, quality: str | None = None) -> str:
    """
    Queue hand crafting using real ingredients and game time.

    Returns an action ID.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("craft", locals_to_params(locals()))


@server.tool()
async def shoot_at(position: dict[str, float], seconds: float = 2) -> str:
    """
    Aim/shoot for a bounded duration with real weapons/ammo.

    Executed per tick by the mod.

    This primitive does not establish reliable autonomous
    combat or tactical threat response.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("shoot_at", locals_to_params(locals()))
