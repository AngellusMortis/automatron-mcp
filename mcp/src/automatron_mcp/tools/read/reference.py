"""Game reference tool: the loaded mod set's prototype data."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import GameReferenceResult


@register(scope=Scope.READ)
async def game_reference(
    kind: str | None = None,
    query: str | None = None,
    *,
    offset: int = 0,
    limit: int = 100,
) -> GameReferenceResult:
    """
    Return the game's own prototype data for the loaded mod set, cached per mod set.

    Returns
    -------
    GameReferenceResult
        The matching reference entries.

    """
    return await invoke(
        "game_reference", locals_to_params(locals()), GameReferenceResult
    )  # type: ignore[return-value]
