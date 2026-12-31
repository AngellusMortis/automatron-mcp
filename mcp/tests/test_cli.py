"""Tests for cli: env -> Bridge, heartbeat, main()."""

from __future__ import annotations

import asyncio
import runpy
from typing import Any
lazy from pathlib import Path

import pytest

from automatron_mcp import cli
from automatron_mcp.bridge import Bridge
from automatron_mcp.types import QueueMessage


def test_password_from_env() -> None:
    assert cli.password_from_env({"FACTORIO_RCON_PASSWORD": "pw"}) == "pw"


def test_password_from_env_defaults_empty() -> None:
    assert cli.password_from_env({}) == ""


def test_password_file_is_bom_tolerant_and_stripped(tmp_path: Path) -> None:
    password_file = tmp_path / "rconpw"
    password_file.write_bytes(b"\xef\xbb\xbf  file-pw \n")
    assert (
        cli.password_from_env({"FACTORIO_RCON_PASSWORD_FILE": str(password_file)})
        == "file-pw"
    )


def test_both_passwords_raises(tmp_path: Path) -> None:
    password_file = tmp_path / "rconpw"
    password_file.write_text("file-pw")
    with pytest.raises(ValueError, match="only one"):
        cli.password_from_env(
            {
                "FACTORIO_RCON_PASSWORD": "pw",
                "FACTORIO_RCON_PASSWORD_FILE": str(password_file),
            }
        )


def test_bridge_from_env_defaults() -> None:
    bridge = cli.bridge_from_env({"FACTORIO_RCON_PASSWORD": "pw"})
    assert bridge.host == cli.DEFAULT_HOST
    assert bridge.port == cli.DEFAULT_PORT


def test_bridge_from_env_host_and_port() -> None:
    bridge = cli.bridge_from_env(
        {
            "FACTORIO_RCON_PASSWORD": "pw",
            "FACTORIO_RCON_HOST": "factorio",
            "FACTORIO_RCON_PORT": "27016",
        }
    )
    assert bridge.host == "factorio"
    assert bridge.port == 27016  # noqa: PLR2004


def test_bridge_from_env_rejects_non_integer_port() -> None:
    with pytest.raises(ValueError, match="FACTORIO_RCON_PORT must be an integer"):
        cli.bridge_from_env({"FACTORIO_RCON_PORT": "not-a-port"})


def test_main_rejects_non_integer_mcp_port(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("MCP_PORT", "not-a-port")
    with pytest.raises(ValueError, match="MCP_PORT must be an integer"):
        cli.main()


def test_main_rejects_unknown_mcp_transport(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("MCP_TRANSPORT", "sse")
    with pytest.raises(ValueError, match="MCP_TRANSPORT must be"):
        cli.main()


def test_main_stdio_transport(monkeypatch: pytest.MonkeyPatch) -> None:
    server_ran: list[tuple[Any, ...]] = []

    monkeypatch.setenv("FACTORIO_RCON_PASSWORD", "pw")
    monkeypatch.setenv("MCP_AUTH_DISABLED", "true")
    monkeypatch.setenv("MCP_TRANSPORT", "stdio")

    class FakeServer:
        async def run_http_async(
            self,
            *,
            host: str,
            port: int,
            stateless_http: bool,
            show_banner: bool,
        ) -> None:
            server_ran.append(
                ("http", host, str(port), str(stateless_http), str(show_banner))
            )

        async def run_stdio_async(self, *, show_banner: bool) -> None:
            server_ran.append(("stdio", str(show_banner)))

    monkeypatch.setattr(cli, "bridge_from_env", lambda *_a, **_k: Bridge("pw"))
    monkeypatch.setattr(cli, "configure", lambda _bridge: None)
    monkeypatch.setattr(cli, "server", FakeServer())

    async def _heartbeat(
        _bridge: Bridge, *, ready: asyncio.Event | None = None
    ) -> None:
        if ready is not None:
            ready.set()

    monkeypatch.setattr(cli, "heartbeat", _heartbeat)

    class FakeAnyio:
        @staticmethod
        def run(fn: Any, *args: Any) -> None:  # noqa: ANN401
            asyncio.run(fn(*args))

    monkeypatch.setattr(cli, "anyio", FakeAnyio())
    cli.main()
    assert server_ran == [("stdio", "False")]


def test_heartbeat_polls_on_interval(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """The heartbeat task polls, sleeps, and polls again."""
    calls: list[str] = []
    bridge = Bridge("pw")

    async def _invoke(operation: str, *_args: object, **_kw: object) -> cli.PollResult:
        calls.append(operation)
        return cli.PollResult()

    async def _call(op: str, *_args: object, **_kw: object) -> dict[str, object]:
        calls.append(op)
        return {}

    async def _enabled_scopes() -> set[Any]:
        return set()

    monkeypatch.setattr(cli, "invoke", _invoke)
    monkeypatch.setattr(cli, "enabled_scopes", _enabled_scopes)
    monkeypatch.setattr(cli, "set_tools", lambda **_kw: None)
    monkeypatch.setattr(cli, "sync", lambda: asyncio.sleep(0))
    bridge.call = _call  # type: ignore[ty:invalid-assignment]
    sleeps = iter([None, None])

    async def _sleep(_timeout: float) -> None:
        next(sleeps)
        raise asyncio.CancelledError

    monkeypatch.setattr(asyncio, "sleep", _sleep)
    with pytest.raises(asyncio.CancelledError):
        asyncio.run(cli.heartbeat(bridge))
    assert calls == ["poll"]


def test_heartbeat_drains_scopes_changed_and_acks(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """A scopes_changed message re-probes scopes, then acks after applying."""
    calls: list[tuple[str, object]] = []
    bridge = Bridge("pw")

    async def _invoke(operation: str, *_args: object, **_kw: object) -> cli.PollResult:
        calls.append((operation, None))
        return cli.PollResult(
            messages=[QueueMessage(id="1-1", type="scopes_changed", payload={})]
        )

    async def _call(
        op: str, params: object, *_args: object, **_kw: object
    ) -> dict[str, object]:
        calls.append((op, params))
        return {}

    async def _enabled_scopes() -> set[Any]:
        calls.append(("enabled_scopes", None))
        return set()

    monkeypatch.setattr(cli, "invoke", _invoke)
    monkeypatch.setattr(cli, "enabled_scopes", _enabled_scopes)
    monkeypatch.setattr(
        cli, "set_tools", lambda **_kw: calls.append(("set_tools", _kw))
    )
    monkeypatch.setattr(cli, "sync", lambda: asyncio.sleep(0))
    bridge.call = _call  # type: ignore[ty:invalid-assignment]

    async def _sleep(_timeout: float) -> None:
        raise asyncio.CancelledError

    monkeypatch.setattr(asyncio, "sleep", _sleep)
    with pytest.raises(asyncio.CancelledError):
        asyncio.run(cli.heartbeat(bridge))
    assert calls == [
        ("poll", None),
        ("enabled_scopes", None),
        ("set_tools", {"scopes": set(), "connected": True}),
        ("ack", {"id": "1-1"}),
    ]


def test_heartbeat_skips_reprobe_on_empty_queue_after_first(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """An empty queue after the first probe does not re-probe scopes."""
    calls: list[str] = []
    bridge = Bridge("pw")

    async def _invoke(operation: str, *_args: object, **_kw: object) -> cli.PollResult:
        calls.append(operation)
        return cli.PollResult()

    async def _enabled_scopes() -> set[Any]:
        calls.append("enabled_scopes")
        return set()

    monkeypatch.setattr(cli, "invoke", _invoke)
    monkeypatch.setattr(cli, "enabled_scopes", _enabled_scopes)
    monkeypatch.setattr(cli, "set_tools", lambda **_kw: calls.append("set_tools"))
    monkeypatch.setattr(cli, "sync", lambda: asyncio.sleep(0))

    async def _sleep(_timeout: float) -> None:
        raise asyncio.CancelledError

    monkeypatch.setattr(asyncio, "sleep", _sleep)
    with pytest.raises(asyncio.CancelledError):
        asyncio.run(cli.heartbeat(bridge))
    assert calls == ["poll", "enabled_scopes", "set_tools"]


def test_heartbeat_failed_poll_hides_tools(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """A failed poll hides every scope, leaving only always-on tools."""
    calls: list[tuple[str, object]] = []
    bridge = Bridge("pw")

    async def _invoke(operation: str, *_args: object, **_kw: object) -> cli.PollResult:
        calls.append((operation, None))
        msg = "dropped"
        raise OSError(msg)

    monkeypatch.setattr(cli, "invoke", _invoke)
    monkeypatch.setattr(
        cli, "set_tools", lambda **_kw: calls.append(("set_tools", _kw))
    )
    monkeypatch.setattr(cli, "sync", lambda: asyncio.sleep(0))

    async def _sleep(_timeout: float) -> None:
        raise asyncio.CancelledError

    monkeypatch.setattr(asyncio, "sleep", _sleep)
    with pytest.raises(asyncio.CancelledError):
        asyncio.run(cli.heartbeat(bridge))
    assert calls == [
        ("poll", None),
        ("set_tools", {"scopes": set(), "connected": False}),
    ]


def test_heartbeat_sets_ready_after_first_set_tools(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """ready fires only once the first set_tools + sync have run."""
    bridge = Bridge("pw")
    ready = asyncio.Event()

    async def _invoke(_operation: str, *_args: object, **_kw: object) -> cli.PollResult:
        return cli.PollResult()

    async def _enabled_scopes() -> set[Any]:
        return set()

    monkeypatch.setattr(cli, "invoke", _invoke)
    monkeypatch.setattr(cli, "enabled_scopes", _enabled_scopes)
    monkeypatch.setattr(cli, "set_tools", lambda **_kw: None)
    monkeypatch.setattr(cli, "sync", lambda: asyncio.sleep(0))

    async def _sleep(delay: float) -> None:
        if delay > 0:
            raise asyncio.CancelledError

    monkeypatch.setattr(asyncio, "sleep", _sleep)
    with pytest.raises(asyncio.CancelledError):
        asyncio.run(cli.heartbeat(bridge, ready=ready))
    assert ready.is_set()


def test_main_builds_bridge_starts_heartbeat_and_runs_server(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    built: dict[str, Any] = {}  # test capture bag, not a tool boundary
    server_ran: list[tuple[Any, ...]] = []

    monkeypatch.setenv("FACTORIO_RCON_PASSWORD", "pw")
    monkeypatch.setenv("MCP_AUTH_DISABLED", "true")

    original_bridge_from_env = cli.bridge_from_env

    def _bridge_from_env(environ: dict[str, str] | None = None) -> Bridge:
        built["bridge"] = original_bridge_from_env(environ)
        return built["bridge"]

    class FakeServer:
        async def run_http_async(
            self,
            *,
            host: str,
            port: int,
            stateless_http: bool,
            show_banner: bool,
        ) -> None:
            server_ran.append(("http", host, port, stateless_http, show_banner))

        async def run_stdio_async(self, *, show_banner: bool) -> None:
            server_ran.append(("stdio", show_banner))

    monkeypatch.setattr(cli, "bridge_from_env", _bridge_from_env)
    monkeypatch.setattr(cli, "configure", lambda _bridge: None)
    monkeypatch.setattr(cli, "server", FakeServer())

    async def _heartbeat(
        _bridge: Bridge, *, ready: asyncio.Event | None = None
    ) -> None:
        if ready is not None:
            ready.set()

    monkeypatch.setattr(cli, "heartbeat", _heartbeat)

    class FakeAnyio:
        @staticmethod
        def run(fn: Any, *args: Any) -> None:  # noqa: ANN401
            asyncio.run(fn(*args))

    monkeypatch.setattr(cli, "anyio", FakeAnyio())
    cli.main()
    assert built["bridge"].host == cli.DEFAULT_HOST
    assert built["bridge"].port == cli.DEFAULT_PORT
    assert server_ran == [
        ("http", cli.DEFAULT_MCP_HOST, cli.DEFAULT_MCP_PORT, False, False)
    ]


def test_main_module_delegates_to_cli_app(monkeypatch: pytest.MonkeyPatch) -> None:
    called: list[bool] = []
    # __main__ re-imports app from cli, so patch the source it binds from.
    monkeypatch.setattr(cli, "app", lambda: called.append(True))
    runpy.run_module("automatron_mcp.__main__", run_name="__main__")
    assert called == [True]
