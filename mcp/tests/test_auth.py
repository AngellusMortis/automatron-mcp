"""Tests for ``auth``: env parsing, resolution, and the FastMCP wiring."""

from __future__ import annotations

import asyncio
import logging
from datetime import UTC, datetime, timedelta
from typing import Any
from unittest.mock import MagicMock

import pytest
from fastmcp.server.auth import AccessToken

from automatron_mcp import cli
from automatron_mcp.auth import (
    AUTH_DISABLED_WARNING,
    BearerTokenVerifier,
    Token,
    UserTokenStore,
    auth_disabled,
    auth_from_env,
    client_token_from_env,
    resolve,
    set_auth,
    user_token_expiration_from_env,
)
from automatron_mcp.registry import Scope
from automatron_mcp.scopes import set_tools
from automatron_mcp.server import server


@pytest.fixture(autouse=True)
def _restore_server_auth() -> Any:  # noqa: ANN401
    yield
    set_auth(None)
    set_tools(scopes=set(Scope), connected=True)


def test_client_token_from_env_defaults_to_test123() -> None:
    assert client_token_from_env({}) == "test123"
    assert client_token_from_env({"MCP_AUTH_TOKEN": ""}) == "test123"
    assert client_token_from_env({"MCP_AUTH_TOKEN": "custom"}) == "custom"


def test_auth_from_env_unset_and_empty() -> None:
    assert auth_from_env({}) == []
    assert auth_from_env({"MCP_AUTH_TOKEN": ""}) == []
    assert auth_from_env({"MCP_AUTH_TOKENS": ""}) == []


def test_auth_from_env_full_token_gets_all_scopes() -> None:
    tokens = auth_from_env({"MCP_AUTH_TOKEN": "full"})
    assert tokens == [Token(token="full", scopes=frozenset(Scope), name=None)]  # noqa: S106


def test_auth_from_env_read_token_gets_read_only() -> None:
    tokens = auth_from_env({"MCP_READ_AUTH_TOKEN": "ro"})
    assert tokens == [Token(token="ro", scopes=frozenset({Scope.READ}), name=None)]  # noqa: S106


def test_auth_from_env_parses_token_list() -> None:
    tokens = auth_from_env(
        {
            "MCP_AUTH_TOKENS": (
                '[{"name": "claude", "scopes": ["read", "player"],'
                ' "token": "claude-token"}]'
            )
        }
    )
    assert tokens == [
        Token(
            token="claude-token",  # noqa: S106
            scopes=frozenset({Scope.READ, Scope.PLAYER}),
            name="claude",
        )
    ]


def test_auth_from_env_order_is_full_read_then_list() -> None:
    tokens = auth_from_env(
        {
            "MCP_AUTH_TOKENS": '[{"scopes": ["read"], "token": "listed"}]',
            "MCP_READ_AUTH_TOKEN": "ro",
            "MCP_AUTH_TOKEN": "full",
        }
    )
    assert [t.token for t in tokens] == ["full", "ro", "listed"]


def test_auth_from_env_rejects_unknown_scope() -> None:
    with pytest.raises(ValueError, match="unknown scope"):
        auth_from_env({"MCP_AUTH_TOKENS": '[{"scopes": ["nope"], "token": "t"}]'})


def test_auth_from_env_rejects_missing_token() -> None:
    with pytest.raises(ValueError, match="token is required"):
        auth_from_env({"MCP_AUTH_TOKENS": '[{"scopes": ["read"]}]'})


def test_auth_from_env_rejects_non_array() -> None:
    with pytest.raises(ValueError, match="must be a JSON array"):
        auth_from_env({"MCP_AUTH_TOKENS": '{"token": "t"}'})


def test_auth_from_env_rejects_malformed_json() -> None:
    with pytest.raises(ValueError, match="must be a JSON array"):
        auth_from_env({"MCP_AUTH_TOKENS": "[not json"})


def test_auth_from_env_rejects_duplicate_with_different_scopes() -> None:
    with pytest.raises(ValueError, match="duplicate token"):
        auth_from_env(
            {
                "MCP_AUTH_TOKEN": "same",
                "MCP_AUTH_TOKENS": '[{"scopes": ["read"], "token": "same"}]',
            }
        )


def test_auth_from_env_allows_duplicate_with_same_scopes() -> None:
    tokens = auth_from_env(
        {
            "MCP_AUTH_TOKEN": "same",
            "MCP_AUTH_TOKENS": (
                '[{"scopes": ["admin", "agent", "chat", "player", "read", "write"],'
                ' "token": "same"}]'
            ),
        }
    )
    assert len(tokens) == 2  # noqa: PLR2004


def test_resolve_matches_by_constant_time_compare() -> None:
    tokens = [Token(token="secret", scopes=frozenset({Scope.READ}))]  # noqa: S106
    assert resolve(tokens, "secret") is tokens[0]
    assert resolve(tokens, "wrong") is None
    assert resolve(tokens, "") is None
    assert resolve([], "secret") is None


def test_auth_disabled_only_on_true() -> None:
    assert auth_disabled({"MCP_AUTH_DISABLED": "true"})
    assert auth_disabled({"MCP_AUTH_DISABLED": "TRUE"})
    assert not auth_disabled({"MCP_AUTH_DISABLED": "false"})
    assert not auth_disabled({})


async def test_verifier_resolves_known_tokens() -> None:
    verifier = BearerTokenVerifier(
        [Token(token="full", scopes=frozenset(Scope), name="claude")]  # noqa: S106
    )
    token = await verifier.verify_token("full")
    assert isinstance(token, AccessToken)
    assert token.client_id == "claude"
    assert set(token.scopes) == {s.value for s in Scope}
    assert await verifier.verify_token("nope") is None


async def _tool_names() -> set[str]:
    return {tool.name for tool in await server.list_tools()}


async def _prompt_names() -> set[str]:
    return {prompt.name for prompt in await server.list_prompts()}


def test_set_auth_hides_scoped_tools_without_a_token() -> None:
    set_auth(auth_from_env({"MCP_AUTH_TOKEN": "full", "MCP_READ_AUTH_TOKEN": "ro"}))
    set_tools(scopes=set(Scope), connected=True)
    # No token in context: scoped tools are hidden, always-on remain.
    assert asyncio.run(_tool_names()) == {"automatron_ping", "server_status", "health"}
    assert asyncio.run(_prompt_names()) == set()


def test_set_auth_none_shows_everything() -> None:
    set_auth(None)
    set_tools(scopes=set(Scope), connected=True)
    names = asyncio.run(_tool_names())
    assert len(names) == 103  # noqa: PLR2004
    assert asyncio.run(_prompt_names()) == {
        "conversation_executor",
        "recommend_research",
        "what_to_build_next",
        "brief_for_new_player",
    }


def test_set_auth_none_is_idempotent_after_set_auth() -> None:
    set_auth(auth_from_env({"MCP_AUTH_TOKEN": "full"}))
    set_tools(scopes=set(Scope), connected=True)
    set_auth(None)
    set_tools(scopes=set(Scope), connected=True)
    assert len(asyncio.run(_tool_names())) == 103  # noqa: PLR2004


def _main_env(monkeypatch: pytest.MonkeyPatch, **env: str) -> list[Any]:
    """Patch ``cli.main``'s collaborators; returns the captured ``set_auth``."""
    for key, value in env.items():
        monkeypatch.setenv(key, value)
    monkeypatch.setenv("FACTORIO_RCON_PASSWORD", "pw")
    captured: list[Any] = []
    monkeypatch.setattr(cli, "bridge_from_env", lambda *_a, **_k: MagicMock())
    monkeypatch.setattr(cli, "configure", lambda _bridge: None)
    monkeypatch.setattr(cli, "set_auth", lambda *args: captured.append(args))
    monkeypatch.setattr(cli, "heartbeat", _heartbeat)
    monkeypatch.setattr(cli, "server", _FakeServer())
    monkeypatch.setattr(cli, "anyio", _FakeAnyio())
    monkeypatch.setattr(cli, "prompts", MagicMock())
    monkeypatch.setattr(cli, "tools", MagicMock())
    monkeypatch.setattr(cli, "agent_conversation", MagicMock())
    return captured


async def _heartbeat(_bridge: Any, *, ready: asyncio.Event | None = None) -> None:  # noqa: ANN401
    if ready is not None:
        ready.set()


class _FakeServer:
    async def run_http_async(self, **_kw: Any) -> None:  # noqa: ANN401
        return None

    async def run_stdio_async(self, **_kw: Any) -> None:  # noqa: ANN401
        return None


class _FakeAnyio:
    @staticmethod
    def run(fn: Any, *args: Any) -> None:  # noqa: ANN401
        asyncio.run(fn(*args))


def test_main_without_tokens_raises(monkeypatch: pytest.MonkeyPatch) -> None:
    _main_env(monkeypatch)
    with pytest.raises(ValueError, match="No auth tokens configured"):
        cli.main()


def test_main_with_token_sets_auth(monkeypatch: pytest.MonkeyPatch) -> None:
    captured = _main_env(monkeypatch, MCP_AUTH_TOKEN="full")  # noqa: S106
    cli.main()
    assert captured[0][0] == [Token(token="full", scopes=frozenset(Scope), name=None)]  # noqa: S106


def test_main_auth_disabled_warns_and_sets_none(
    monkeypatch: pytest.MonkeyPatch, caplog: pytest.LogCaptureFixture
) -> None:
    captured = _main_env(monkeypatch, MCP_AUTH_DISABLED="true")
    with caplog.at_level(logging.WARNING, logger="automatron_mcp.cli"):
        cli.main()
    assert captured == [(None,)]
    assert AUTH_DISABLED_WARNING in caplog.text


def test_main_auth_disabled_false_still_requires_tokens(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    _main_env(monkeypatch, MCP_AUTH_DISABLED="false")
    with pytest.raises(ValueError, match="No auth tokens configured"):
        cli.main()


def test_user_token_mint_grants_read_and_requested_scopes() -> None:
    store = UserTokenStore(timedelta(hours=8))
    now = datetime(2026, 12, 29, 0, 0, tzinfo=UTC)
    user_token = store.mint("Alice", {Scope.PLAYER}, now=now)
    assert user_token.username == "Alice"
    assert user_token.scopes == frozenset({Scope.PLAYER, Scope.READ})
    assert user_token.expiration == now + timedelta(hours=8)
    assert (
        user_token.expiration.strftime("%Y-%m-%dT%H:%M:%SZ") == "2026-12-29T08:00:00Z"
    )
    assert store.resolve(user_token.token, now=now) is user_token
    assert store.resolve("wrong", now=now) is None


def test_user_token_mint_replaces_previous_token() -> None:
    store = UserTokenStore(timedelta(hours=8))
    now = datetime(2026, 12, 29, 0, 0, tzinfo=UTC)
    first = store.mint("Alice", {Scope.PLAYER}, now=now)
    second = store.mint("Alice", {Scope.WRITE}, now=now)
    assert first.token != second.token
    assert store.resolve(first.token, now=now) is None
    assert store.resolve(second.token, now=now) is second


def test_user_token_expiry_deletes_the_token() -> None:
    store = UserTokenStore(timedelta(minutes=1))
    now = datetime(2026, 12, 29, 0, 0, tzinfo=UTC)
    user_token = store.mint("Alice", set(), now=now)
    later = now + timedelta(minutes=2)
    assert store.resolve(user_token.token, now=later) is None
    store.purge(now=later)
    assert store.tokens() == []


def test_user_token_expiration_from_env_parses() -> None:
    assert user_token_expiration_from_env({}) == timedelta(hours=8)
    assert user_token_expiration_from_env(
        {"MCP_USER_AUTH_TOKEN_EXPIRATION": "3600"}
    ) == timedelta(hours=1)
    assert user_token_expiration_from_env(
        {"MCP_USER_AUTH_TOKEN_EXPIRATION": "1h30m"}
    ) == timedelta(hours=1, minutes=30)
    with pytest.raises(ValueError, match="must be seconds"):
        user_token_expiration_from_env({"MCP_USER_AUTH_TOKEN_EXPIRATION": "soon"})
