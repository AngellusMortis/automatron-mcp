"""CLI: build the bridge from the environment and run the server."""

from __future__ import annotations

import asyncio
import contextlib
import os
from pathlib import Path

import anyio

from . import tools  # noqa: F401  # importing registers every tool module
from .bridge import Bridge
from .server import configure, server

ERROR_BOTH_PASSWORDS = (
    "Set only one of FACTORIO_RCON_PASSWORD and FACTORIO_RCON_PASSWORD_FILE"
)

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 27075
HEARTBEAT_INTERVAL = 2


def password_from_env(
    environ: dict[str, str] | os._Environ[str] | None = None,
) -> str:
    """
    Resolve the RCON password from the environment.

    Parameters
    ----------
    environ : dict[str, str] | None, optional
        Environment mapping to read; defaults to ``os.environ``.

    Returns
    -------
    str
        The password from ``FACTORIO_RCON_PASSWORD`` or, when set,
        the stripped contents of ``FACTORIO_RCON_PASSWORD_FILE``.

    Raises
    ------
    ValueError
        If both password variables are set.

    """
    env = os.environ if environ is None else environ
    password = env.get("FACTORIO_RCON_PASSWORD", "")
    password_file = env.get("FACTORIO_RCON_PASSWORD_FILE")
    if password and password_file is not None:
        msg = ERROR_BOTH_PASSWORDS
        raise ValueError(msg)
    if password_file is not None:
        password = Path(password_file).read_text(encoding="utf-8-sig").strip()
    return password


def bridge_from_env(
    environ: dict[str, str] | os._Environ[str] | None = None,
) -> Bridge:
    """
    Build a ``Bridge`` from the environment.

    Parameters
    ----------
    environ : dict[str, str] | None, optional
        Environment mapping to read; defaults to ``os.environ``.

    Returns
    -------
    Bridge
        A bridge for ``FACTORIO_RCON_HOST`` / ``FACTORIO_RCON_PORT``,
        defaulting to ``127.0.0.1:27075``.

    Raises
    ------
    ValueError
        If both password variables are set (via ``password_from_env``)
        or the port is not an integer.

    """
    env = os.environ if environ is None else environ
    try:
        port = int(env.get("FACTORIO_RCON_PORT", str(DEFAULT_PORT)))
    except ValueError as exc:
        msg = "FACTORIO_RCON_PORT must be an integer"
        raise ValueError(msg) from exc
    return Bridge(
        password_from_env(env),
        env.get("FACTORIO_RCON_HOST", DEFAULT_HOST),
        port,
    )


async def heartbeat(bridge: Bridge) -> None:
    """
    Ping the game every few seconds on the event loop.

    Parameters
    ----------
    bridge : Bridge
        Transport to ping; failures are swallowed.

    """
    while True:
        with contextlib.suppress(OSError, RuntimeError):
            await bridge.call("ping")
        await asyncio.sleep(HEARTBEAT_INTERVAL)


async def _run(bridge: Bridge) -> None:
    """Run the stdio server with the heartbeat task on the same loop."""
    task = asyncio.create_task(heartbeat(bridge))
    try:
        await server.run_stdio_async()
    finally:
        task.cancel()
        with contextlib.suppress(asyncio.CancelledError):
            await task


def main() -> None:
    """Run the MCP server from environment configuration."""
    bridge = bridge_from_env()
    configure(bridge)
    anyio.run(_run, bridge)


if __name__ == "__main__":  # pragma: no cover
    main()  # pragma: no cover
