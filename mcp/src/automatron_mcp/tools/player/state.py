"""Player state tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke
from automatron_mcp.types import (
    PlayerStatusResult,
    RenamePlayerResult,
    RespawnPlayerResult,
    SetPlayerColorResult,
)


@register(scope=Scope.PLAYER)
async def get_player_status() -> PlayerStatusResult:
    """
    Read the independent AI character's actual inventory, position and action.

    Returns
    -------
    PlayerStatusResult
        The tool result as a model.

    """
    return await invoke("player_status", model=PlayerStatusResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def respawn_player() -> RespawnPlayerResult:
    """
    Respawn the independent AI character if it is dead or.

    absent.

    Returns
    -------
    RespawnPlayerResult
        The tool result as a model.

    """
    return await invoke("respawn_player", {}, RespawnPlayerResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def rename_player(name: str) -> RenamePlayerResult:
    """
    Rename the AI engineer.

    Returns
    -------
    RenamePlayerResult
        The tool result as a model.

    """
    return await invoke("rename_player", {"name": name}, RenamePlayerResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def set_player_color(r: float, g: float, b: float) -> SetPlayerColorResult:
    """
    Set the AI engineer's color (each channel 0 to 255).

    Returns
    -------
    SetPlayerColorResult
        The tool result as a model.

    """
    return await invoke(
        "set_player_color", {"r": r, "g": g, "b": b}, SetPlayerColorResult
    )  # type: ignore[return-value]
