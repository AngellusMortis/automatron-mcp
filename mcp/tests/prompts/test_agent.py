"""Tests for the agent scope prompts: static instruction text, no live data."""

from __future__ import annotations

import asyncio

from mcp.types import TextContent

from automatron_mcp.prompts import agent  # noqa: F401  # importing registers the prompt
from automatron_mcp.server import server


def test_conversation_executor_prompt() -> None:
    async def run() -> str:
        result = await server.render_prompt("conversation_executor")
        content = result.messages[0].content
        assert isinstance(content, TextContent)
        return content.text

    text = asyncio.run(run())
    assert "conversation_poll" in text
    assert "conversation_claim" in text
    assert "conversation_reply" in text
    assert "conversation_release" in text
    assert "blueprint-delivery tool" in text
    assert "agent name" in text.lower()
    assert "players are allowed" in text.lower()
    assert "automatron_ping" in text
    assert "codemode" in text.lower()
    assert "spawn background subagent" in text.lower()
    assert "register_agent" in text
    assert "register_agent(agent, players)" in text
    assert "MCP_AGENTS" not in text
    assert "MCP_AGENT" not in text
    assert "tools/list" in text
    assert "foreground" in text.lower()
    assert "subagent" in text.lower()
    assert "Automatron MCP" not in text
    assert "Factorio MCP" not in text
