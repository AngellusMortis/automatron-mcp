"""Player action tools that start an action."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import CraftResult, MoveToResult, Position, ShootAtResult


@register(scope=Scope.PLAYER)
async def move_to(
    x: float,
    y: float,
    surface: str | None = None,
    within: float = 0.5,
    timeout_seconds: float = 120,
) -> MoveToResult:
    """
    Walk with the engine pathfinder. Returns an action ID.

    Never teleports.

    Returns
    -------
    MoveToResult
        The tool result as a model.

    """
    timeout = timeout_seconds
    return await invoke("move_to", locals_to_params(locals()), MoveToResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def craft(recipe: str, count: int = 1, quality: str | None = None) -> CraftResult:
    """
    Queue hand crafting using real ingredients and game time.

    Returns an action ID.

    Returns
    -------
    CraftResult
        The tool result as a model.

    """
    return await invoke("craft", locals_to_params(locals()), CraftResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def shoot_at(position: Position, seconds: float = 2) -> ShootAtResult:
    """
    Aim/shoot for a bounded duration with real weapons/ammo.

    Executed per tick by the mod.

    This primitive does not establish reliable autonomous
    combat or tactical threat response.

    Returns
    -------
    ShootAtResult
        The tool result as a model.

    """
    return await invoke("shoot_at", locals_to_params(locals()), ShootAtResult)  # type: ignore[return-value]
