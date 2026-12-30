"""Announce tool: broadcast a sanitized message to everyone."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import ChatResult


@register(scope=Scope.CHAT)
async def announce(text: str) -> ChatResult:
    """
    Broadcast a message to everyone in-game.

    Sanitized in the mod: 300 chars, control characters stripped.

    Returns
    -------
    ChatResult
        Whether the message was printed.

    """
    return await invoke("chat_announce", locals_to_params(locals()), ChatResult)  # type: ignore[return-value]
