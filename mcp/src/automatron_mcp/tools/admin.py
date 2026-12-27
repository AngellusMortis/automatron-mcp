"""Lua escape hatch tool."""

from __future__ import annotations

from automatron_mcp.server import invoke_lua, server


@server.tool()
async def execute_lua(code: str) -> str:
    """
    Run explicit administrative Lua for advanced game/mod.

    capabilities not covered above.

    Use rcon.print(helpers.table_to_json(...)) to return data.
    Obtain the independent character through
    remote.call('automatron-mcp','get_agent'). This has full
    game scripting power: use the specific tools for ordinary
    gameplay and respect the user's task scope.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke_lua(code)
