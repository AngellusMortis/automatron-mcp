"""
Conversation tools: register, poll, claim, release, reply and deliver blueprints.

Agent scope: a chat agent answers in-game messages. The MCP routes by
agent name — ``conversation_poll`` only returns that agent's pending
messages, and every other tool acts on one message id that already
carries its agent.
"""

from __future__ import annotations

from automatron_mcp.agents import registry_for_poll
from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    ConversationClaimResult,
    ConversationOkResult,
    ConversationPollResult,
)

# The conversation tools, hidden when the in-game setting is off.
CONVERSATION_TOOLS = (
    "register_agent",
    "conversation_poll",
    "conversation_claim",
    "conversation_release",
    "conversation_reply",
    "conversation_deliver_blueprint",
)


@register(scope=Scope.AGENT)
async def register_agent(agent: str, players: list[str]) -> ConversationOkResult:
    """
    Register an agent and the players allowed to use it.

    Merges one entry into the mod's agent registry, leaving other
    agents untouched. An empty ``players`` list allows every player.
    Also updates the MCP-side registry so the next
    ``conversation_poll`` re-pushes the same list.

    Returns
    -------
    ConversationOkResult
        The tool result as a model.

    """
    _REGISTRY[agent] = players
    return await invoke(
        "register_agent", locals_to_params(locals()), ConversationOkResult
    )  # type: ignore[return-value]


@register(scope=Scope.AGENT)
async def conversation_poll(
    agent: str,
    *,
    llm_ok: bool = True,
) -> ConversationPollResult:
    """
    Poll one agent's pending conversation messages.

    Returns only messages destined for ``agent``. Pushes the MCP's
    agent registry to the mod so the in-game UI can list only the
    agents a player has access to.

    Returns
    -------
    ConversationPollResult
        The tool result as a model.

    """
    params = locals_to_params(locals())
    # dict[str, Any] stays: typing is handled by tools invoking the bridge.
    params["registry"] = registry_for_poll(_REGISTRY, agent)
    return await invoke("conversation_poll", params, ConversationPollResult)  # type: ignore[return-value]


@register(scope=Scope.AGENT)
async def conversation_claim(id: int) -> ConversationClaimResult:  # noqa: A002
    """
    Claim one pending message: mark it thinking and read its context.

    Returns the message, its last answered Q&A pairs and a read-only
    snapshot of the engineer and base.

    Returns
    -------
    ConversationClaimResult
        The tool result as a model.

    """
    return await invoke(
        "conversation_claim", locals_to_params(locals()), ConversationClaimResult
    )  # type: ignore[return-value]


@register(scope=Scope.AGENT)
async def conversation_release(id: int) -> ConversationOkResult:  # noqa: A002
    """
    Put a thinking message back in the queue, marking the agent offline.

    Returns
    -------
    ConversationOkResult
        The tool result as a model.

    """
    return await invoke(
        "conversation_release", locals_to_params(locals()), ConversationOkResult
    )  # type: ignore[return-value]


@register(scope=Scope.AGENT)
async def conversation_reply(id: int, text: str) -> ConversationOkResult:  # noqa: A002
    """
    Answer a thinking message and print the reply to its player.

    Returns
    -------
    ConversationOkResult
        The tool result as a model.

    """
    return await invoke(
        "conversation_reply", locals_to_params(locals()), ConversationOkResult
    )  # type: ignore[return-value]


@register(scope=Scope.AGENT)
async def conversation_deliver_blueprint(
    id: int,  # noqa: A002
    data: str,
    label: str | None = None,
) -> ConversationOkResult:
    """
    Drop one blueprint into the asking player's inventory, once per message.

    Returns
    -------
    ConversationOkResult
        The tool result as a model.

    """
    return await invoke(
        "conversation_deliver_blueprint",
        locals_to_params(locals()),
        ConversationOkResult,
    )  # type: ignore[return-value]


# Set by ``automatron_mcp.cli.main`` from the environment; empty until then.
_REGISTRY: dict[str, list[str]] = {}
