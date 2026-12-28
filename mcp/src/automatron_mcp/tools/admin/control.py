"""Admin control tools: console commands, game speed and tick pause."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    ExecuteCommandResult,
    SetGameSpeedResult,
    SetTickPausedResult,
)


@register(scope=Scope.ADMIN)
async def execute_command(
    name: str,  # param name is the mod's
    parameter: str | None = None,
) -> ExecuteCommandResult:
    """
    Run a console command through the mod's command table.

    Admin scope: any console command disables achievements.

    Returns
    -------
    ExecuteCommandResult
        The tool result as a model.

    """
    return await invoke(
        "execute_command", locals_to_params(locals()), ExecuteCommandResult
    )  # type: ignore[return-value]


@register(scope=Scope.ADMIN)
async def set_game_speed(speed: float) -> SetGameSpeedResult:  # param name is the mod's
    """
    Set the game speed, clamped to 0.01 to 1000.

    Admin scope: speed changes disable achievements.

    Returns
    -------
    SetGameSpeedResult
        The tool result as a model.

    """
    return await invoke(
        "set_game_speed", locals_to_params(locals()), SetGameSpeedResult
    )  # type: ignore[return-value]


@register(scope=Scope.ADMIN)
async def set_tick_paused(*, tick_paused: bool) -> SetTickPausedResult:
    """
    Pause or resume the game tick.

    Admin scope: pausing disables achievements.

    Returns
    -------
    SetTickPausedResult
        The tool result as a model.

    """
    return await invoke(
        "set_tick_paused", locals_to_params(locals()), SetTickPausedResult
    )  # type: ignore[return-value]
