"""Player state tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke
from automatron_mcp.types import (
    AgentStatusResult,
    RenameAgentResult,
    RespawnAgentResult,
    SetAgentColorResult,
)


@register(scope=Scope.PLAYER)
async def get_agent_status() -> AgentStatusResult:
    """
    Read the independent AI character's actual inventory, position and action.

    Returns
    -------
    AgentStatusResult
        The tool result as a model.

    """
    return await invoke("agent_status", model=AgentStatusResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def respawn_agent() -> RespawnAgentResult:
    """
    Respawn the independent AI character if it is dead or.

    absent.

    Returns
    -------
    RespawnAgentResult
        The tool result as a model.

    """
    return await invoke("respawn_agent", {}, RespawnAgentResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def rename_agent(name: str) -> RenameAgentResult:
    """
    Rename the AI engineer.

    Returns
    -------
    RenameAgentResult
        The tool result as a model.

    """
    return await invoke("rename_agent", {"name": name}, RenameAgentResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def set_agent_color(r: float, g: float, b: float) -> SetAgentColorResult:
    """
    Set the AI engineer's color (each channel 0 to 255).

    Returns
    -------
    SetAgentColorResult
        The tool result as a model.

    """
    return await invoke(
        "set_agent_color", {"r": r, "g": g, "b": b}, SetAgentColorResult
    )  # type: ignore[return-value]
