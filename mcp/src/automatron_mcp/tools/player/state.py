"""Player state tools."""

from __future__ import annotations

from automatron_mcp.server import invoke, server


@server.tool()
async def get_agent_status() -> str:
    """
    Read the independent AI character's actual inventory, position and action.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("agent_status")


@server.tool()
async def respawn_agent() -> str:
    """
    Respawn the independent AI character if it is dead or.

    absent.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("respawn_agent", {})
