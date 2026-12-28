"""Player action lifecycle tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke
from automatron_mcp.types import ActionStatusResult, CancelActionResult


@register(scope=Scope.PLAYER)
async def get_action_status(action_id: str | None = None) -> ActionStatusResult:
    """
    Read completion, cancellation or failure of the current.

    or most recent action.

    Returns
    -------
    ActionStatusResult
        The tool result as a model.

    """
    return await invoke("action_status", {"action_id": action_id}, ActionStatusResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def cancel_action() -> CancelActionResult:
    """
    Stop the AI character and cancel its current action,.

    returning crafting ingredients.

    Returns
    -------
    CancelActionResult
        The tool result as a model.

    """
    return await invoke("cancel_action", model=CancelActionResult)  # type: ignore[return-value]
