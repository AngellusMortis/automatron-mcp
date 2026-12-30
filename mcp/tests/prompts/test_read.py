"""Tests for the read scope prompts: static instruction text, no live data."""

from __future__ import annotations

import asyncio

from mcp.types import TextContent

from automatron_mcp.prompts import read  # noqa: F401  # importing registers the prompts
from automatron_mcp.server import server


def _render(name: str) -> str:
    async def run() -> str:
        result = await server.render_prompt(name)
        content = result.messages[0].content
        assert isinstance(content, TextContent)
        return content.text

    return asyncio.run(run())


def test_recommend_research_prompt() -> None:
    text = _render("recommend_research")
    assert "research" in text
    assert "production_stats" in text
    assert "attention" in text
    assert "memory_metrics" in text
    assert "list_recipes" in text
    assert "inspect_threats" in text
    assert "never claim" in text.lower()


def test_what_to_build_next_prompt() -> None:
    text = _render("what_to_build_next")
    assert "attention" in text
    assert "production_stats" in text
    assert "observe" in text
    assert "list_recipes" in text
    assert "plan_production" in text
    assert "inspect_transport" in text
    assert "inspect_defenses" in text
    assert "one build" in text.lower()


def test_brief_for_new_player_prompt() -> None:
    text = _render("brief_for_new_player")
    assert "get_world" in text
    assert "get_player_status" in text
    assert "attention" in text
    assert "production_stats" in text
    assert "research" in text
    assert "where you are" in text.lower()
    assert "what the base does" in text.lower()
    assert "what is in progress" in text.lower()
    assert "what needs doing" in text.lower()
