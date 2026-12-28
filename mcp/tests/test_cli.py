"""Tests for cli: env -> Bridge, heartbeat, main()."""

from __future__ import annotations

import asyncio
import runpy
from pathlib import Path
from typing import Any

import pytest

from automatron_mcp import cli
from automatron_mcp.bridge import Bridge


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
    monkeypatch.setenv("MCP_TRANSPORT", "stdio")

    class FakeServer:
        async def run_http_async(
            self, *, host: str, port: int, stateless_http: bool
        ) -> None:
            server_ran.append(("http", host, str(port), str(stateless_http)))

        async def run_stdio_async(self) -> None:
            server_ran.append(("stdio",))

    monkeypatch.setattr(cli, "bridge_from_env", lambda *_a, **_k: Bridge("pw"))
    monkeypatch.setattr(cli, "configure", lambda _bridge: None)
    monkeypatch.setattr(cli, "server", FakeServer())

    class FakeAnyio:
        @staticmethod
        def run(fn: Any, *args: Any) -> None:  # noqa: ANN401
            asyncio.run(fn(*args))

    monkeypatch.setattr(cli, "anyio", FakeAnyio())
    cli.main()
    assert server_ran == [("stdio",)]


def test_heartbeat_pings_on_interval(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """The heartbeat task pings, sleeps, and pings again."""
    pings: list[str] = []
    bridge = Bridge("pw")

    async def _call(op: str, *_args: object, **_kw: object) -> dict[str, object]:
        pings.append(op)
        return {}

    bridge.call = _call  # type: ignore[ty:invalid-assignment]
    sleeps = iter([None, None])

    async def _sleep(_timeout: float) -> None:
        next(sleeps)
        raise asyncio.CancelledError

    monkeypatch.setattr(asyncio, "sleep", _sleep)
    with pytest.raises(asyncio.CancelledError):
        asyncio.run(cli.heartbeat(bridge))
    assert pings == ["ping"]


def test_main_builds_bridge_starts_heartbeat_and_runs_server(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    built: dict[str, Any] = {}  # test capture bag, not a tool boundary
    server_ran: list[tuple[Any, ...]] = []

    monkeypatch.setenv("FACTORIO_RCON_PASSWORD", "pw")

    original_bridge_from_env = cli.bridge_from_env

    def _bridge_from_env(environ: dict[str, str] | None = None) -> Bridge:
        built["bridge"] = original_bridge_from_env(environ)
        return built["bridge"]

    class FakeServer:
        async def run_http_async(
            self, *, host: str, port: int, stateless_http: bool
        ) -> None:
            server_ran.append(("http", host, port, stateless_http))

        async def run_stdio_async(self) -> None:
            server_ran.append(("stdio",))

    monkeypatch.setattr(cli, "bridge_from_env", _bridge_from_env)
    monkeypatch.setattr(cli, "configure", lambda _bridge: None)
    monkeypatch.setattr(cli, "server", FakeServer())

    class FakeAnyio:
        @staticmethod
        def run(fn: Any, *args: Any) -> None:  # noqa: ANN401
            asyncio.run(fn(*args))

    monkeypatch.setattr(cli, "anyio", FakeAnyio())
    cli.main()
    assert built["bridge"].host == cli.DEFAULT_HOST
    assert built["bridge"].port == cli.DEFAULT_PORT
    assert server_ran == [("http", cli.DEFAULT_MCP_HOST, cli.DEFAULT_MCP_PORT, True)]


def test_main_module_delegates_to_cli_main(monkeypatch: pytest.MonkeyPatch) -> None:
    called: list[bool] = []
    # __main__ re-imports main from cli, so patch the source it binds from.
    monkeypatch.setattr(cli, "main", lambda: called.append(True))
    runpy.run_module("automatron_mcp.__main__", run_name="__main__")
    assert called == [True]


def test_cli_module_guard_runs_main() -> None:
    # __package__ makes the relative imports resolve under exec; patching
    # main between the definition and the guard proves the guard calls it.
    source = Path(cli.__file__).read_text()
    head, guard = source.rsplit('if __name__ == "__main__":', 1)
    namespace: dict[str, Any] = {  # exec globals bag
        "__name__": "__main__",
        "__package__": "automatron_mcp",
        "__file__": str(cli.__file__),
    }
    exec(compile(head, str(cli.__file__), "exec"), namespace)  # noqa: S102
    called: list[bool] = []
    namespace["main"] = lambda: called.append(True)
    exec(  # noqa: S102
        compile('if __name__ == "__main__":' + guard, str(cli.__file__), "exec"),
        namespace,
    )
    assert called == [True]
