"""Control write tools: save the game."""

from __future__ import annotations

from automatron_mcp.server import invoke, server
from automatron_mcp.types import SaveGameResult


@server.tool()
async def save_game() -> SaveGameResult:
    """
    Save the game to the server save.

    A normal player can do this; it mutates save state directly, not
    through the AI engineer.

    Returns
    -------
    SaveGameResult
        The tool result as a model.

    """
    return await invoke("save_game", model=SaveGameResult)  # type: ignore[return-value]
