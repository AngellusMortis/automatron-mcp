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


@server.tool()
async def rename_agent(name: str) -> str:
    """
    Rename the AI engineer.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("rename_agent", {"name": name})


@server.tool()
async def set_agent_color(r: float, g: float, b: float) -> str:
    """
    Set the AI engineer's color (each channel 0 to 255).

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("set_agent_color", {"r": r, "g": g, "b": b})
