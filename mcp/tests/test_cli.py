"""Tests for cli: env -> Bridge, heartbeat, main()."""

from __future__ import annotations

import threading
from typing import TYPE_CHECKING, Any

import pytest

from automatron_mcp import cli
from automatron_mcp.bridge import Bridge

if TYPE_CHECKING:
    from pathlib import Path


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


def test_start_heartbeat_pings_until_stopped(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """The heartbeat thread calls bridge.call('ping') on each wait cycle."""
    pings: list[str] = []
    bridge = Bridge("pw")
    bridge.call = lambda op, *_args, **_kw: pings.append(op)  # type: ignore[method-assign]

    waits = iter([False, False, True])

    class FakeEvent:
        def wait(self, _timeout: float) -> bool:
            return next(waits)

        def set(self) -> None:
            pass

    monkeypatch.setattr(threading, "Event", FakeEvent)

    class SyncThread:
        def __init__(self, target: object, *, daemon: bool = False) -> None:
            self._target = target
            _ = daemon  # accepted to match threading.Thread's signature

        def start(self) -> None:
            assert callable(self._target)
            self._target()

    monkeypatch.setattr(threading, "Thread", SyncThread)
    stop = cli.start_heartbeat(bridge)
    assert pings == ["ping", "ping"]
    stop()


def test_main_builds_bridge_starts_heartbeat_and_runs_server(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    built: dict[str, Any] = {}
    server_ran: list[bool] = []

    monkeypatch.setenv("FACTORIO_RCON_PASSWORD", "pw")

    original_bridge_from_env = cli.bridge_from_env

    def _bridge_from_env(environ: dict[str, str] | None = None) -> Bridge:
        built["bridge"] = original_bridge_from_env(environ)
        return built["bridge"]

    class FakeServer:
        def run(self) -> None:
            server_ran.append(True)

    monkeypatch.setattr(cli, "bridge_from_env", _bridge_from_env)
    monkeypatch.setattr(cli, "start_heartbeat", lambda _bridge: lambda: None)
    monkeypatch.setattr(cli, "create_server", lambda _bridge: FakeServer())
    cli.main()
    assert built["bridge"].host == cli.DEFAULT_HOST
    assert built["bridge"].port == cli.DEFAULT_PORT
    assert server_ran == [True]
