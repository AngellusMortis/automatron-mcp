"""Player action lifecycle tools."""

from __future__ import annotations

from automatron_mcp.server import invoke, server


@server.tool()
async def get_action_status(action_id: str | None = None) -> str:
    """
    Read completion, cancellation or failure of the current.

    or most recent action.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("action_status", {"action_id": action_id})


@server.tool()
async def cancel_action() -> str:
    """
    Stop the AI character and cancel its current action,.

    returning crafting ingredients.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("cancel_action")
