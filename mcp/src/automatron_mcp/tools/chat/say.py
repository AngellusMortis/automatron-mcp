"""Say tool: message one player, or everyone when ``player`` is omitted."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import ChatResult


@register(scope=Scope.CHAT)
async def say(text: str, player: str | None = None) -> ChatResult:
    """
    Say a message to one player, or to everyone when ``player`` is omitted.

    Sanitized in the mod: 300 chars, control characters stripped.

    Returns
    -------
    ChatResult
        Whether the message was printed.

    """
    return await invoke("chat_say", locals_to_params(locals()), ChatResult)  # type: ignore[return-value]
