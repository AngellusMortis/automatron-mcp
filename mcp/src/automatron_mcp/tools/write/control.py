"""Control write tools: save the game."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke
from automatron_mcp.types import SaveGameResult


@register(scope=Scope.WRITE)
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
