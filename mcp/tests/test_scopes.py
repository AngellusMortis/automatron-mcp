"""Tests for ``scopes.set_tools``: one entry point, state-driven."""

from __future__ import annotations

import asyncio
from collections.abc import Generator  # noqa: TC003  # used in annotation

import pytest

from automatron_mcp.registry import REGISTRY, Scope
from automatron_mcp.scopes import set_tools
from automatron_mcp.server import server

ALL_SCOPES = set(Scope)
ALWAYS_ON = {"automatron_ping", "server_status", "health"}
TOOL_COUNT = 100


@pytest.fixture(autouse=True)
def _reset_state() -> Generator[None]:
    """Restore every entry to connected-with-all-scopes after each test."""
    yield
    set_tools(scopes=ALL_SCOPES, connected=True)


async def _names() -> set[str]:
    tools = {tool.name for tool in await server.list_tools()}
    prompts = {p.name for p in await server.list_prompts()}
    return tools | prompts


def _scope_names(scope: Scope) -> set[str]:
    return {name for name, entry in REGISTRY.items() if entry.scope is scope}


def test_connected_enables_every_scope() -> None:
    set_tools(scopes=ALL_SCOPES, connected=True)
    names = asyncio.run(_names())
    for scope in ALL_SCOPES:
        assert _scope_names(scope) <= names
    assert len(names) == TOOL_COUNT + 4  # + the four prompts


def test_disconnected_keeps_only_always_enabled() -> None:
    set_tools(scopes=ALL_SCOPES, connected=False)
    assert asyncio.run(_names()) == ALWAYS_ON
    assert asyncio.run(server.list_prompts()) == []
    for name in ALWAYS_ON:
        assert REGISTRY[name].enabled


def test_read_is_added_inside_set_tools() -> None:
    # ``read`` is not passed: it is forced on when connected.
    set_tools(scopes={Scope.ADMIN}, connected=True)
    names = asyncio.run(_names())
    assert _scope_names(Scope.READ) <= names
    assert not _scope_names(Scope.AGENT) & names
    assert not _scope_names(Scope.PLAYER) & names
    assert not _scope_names(Scope.WRITE) & names


def test_agent_requires_chat() -> None:
    set_tools(scopes={Scope.AGENT, Scope.READ}, connected=True)
    names = asyncio.run(_names())
    assert not _scope_names(Scope.AGENT) & names
    set_tools(scopes={Scope.AGENT, Scope.CHAT, Scope.READ}, connected=True)
    names = asyncio.run(_names())
    assert _scope_names(Scope.AGENT) <= names


def test_disabled_scope_is_skipped() -> None:
    set_tools(scopes={Scope.PLAYER, Scope.READ, Scope.WRITE}, connected=True)
    names = asyncio.run(_names())
    assert not _scope_names(Scope.ADMIN) & names
    assert not _scope_names(Scope.AGENT) & names
    assert _scope_names(Scope.PLAYER) <= names
    assert _scope_names(Scope.WRITE) <= names


def test_agent_prompt_follows_the_agent_scope() -> None:
    set_tools(scopes=ALL_SCOPES, connected=True)
    assert {p.name for p in asyncio.run(server.list_prompts())} == {
        "conversation_executor",
        "recommend_research",
        "what_to_build_next",
        "brief_for_new_player",
    }
    set_tools(
        scopes={Scope.ADMIN, Scope.PLAYER, Scope.READ, Scope.WRITE}, connected=True
    )
    # The read prompts stay on: ``read`` cannot be disabled.
    assert {p.name for p in asyncio.run(server.list_prompts())} == {
        "recommend_research",
        "what_to_build_next",
        "brief_for_new_player",
    }


def test_set_tools_is_idempotent() -> None:
    set_tools(scopes=ALL_SCOPES, connected=True)
    first = asyncio.run(_names())
    set_tools(scopes=ALL_SCOPES, connected=True)
    assert asyncio.run(_names()) == first
    set_tools(scopes=set(), connected=False)
    assert asyncio.run(_names()) == ALWAYS_ON


def test_entries_track_their_enabled_state() -> None:
    set_tools(scopes=set(), connected=False)
    assert all(
        not entry.enabled for entry in REGISTRY.values() if not entry.always_enabled
    )
    assert all(entry.enabled for entry in REGISTRY.values() if entry.always_enabled)
    set_tools(scopes=ALL_SCOPES, connected=True)
    assert all(entry.enabled for entry in REGISTRY.values())
