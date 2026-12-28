"""CLI: build the bridge from the environment and run the server."""

from __future__ import annotations

import asyncio
import contextlib
import logging
import os
from pathlib import Path

import anyio
from cyclopts import App

from automatron_mcp import prompts, tools  # noqa: F401  # importing registers every prompt and tool module
from automatron_mcp.agents import agents_from_env
from automatron_mcp.bridge import Bridge
from automatron_mcp.cli.camera import main as camera_main
from automatron_mcp.cli.executor import main as executor_main
from automatron_mcp.cli.probe import main as probe_main
from automatron_mcp.server import configure, server

# PEP 690 lazy import: deferred until main() touches agent.conversation, so
# the agent package (and its tool registrations) load only when the CLI runs.
# `tools/__init__.py` and `prompts/__init__.py` do not import the agent
# packages, so the agent prompts register only when main() runs too.
lazy from automatron_mcp.prompts import agent as prompt_agent
lazy from automatron_mcp.tools import agent

ERROR_BOTH_PASSWORDS = (
    "Set only one of FACTORIO_RCON_PASSWORD and FACTORIO_RCON_PASSWORD_FILE"
)

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 27075
# The MCP server listens on every interface by default: inside a
# container it must be reachable from outside, and the published port
# in compose.yml is what limits exposure.
DEFAULT_MCP_HOST = "0.0.0.0"  # noqa: S104  # bound to all interfaces; compose publishes it
DEFAULT_MCP_PORT = 8000
DEFAULT_MCP_TRANSPORT = "http"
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


async def _run(bridge: Bridge, host: str, port: int, transport: str) -> None:
    """
    Run the server with the heartbeat task on the same loop.

    The transport is chosen by FastMCP: Streamable HTTP by default,
    stdio when ``transport`` is ``"stdio"``.
    """
    task = asyncio.create_task(heartbeat(bridge))
    try:
        if transport == "stdio":
            await server.run_stdio_async()
        else:
            # Stateless: the bridge lock serializes RCON calls, so no
            # session state is needed to keep tool calls safe.
            await server.run_http_async(host=host, port=port, stateless_http=True)
    finally:
        task.cancel()
        with contextlib.suppress(asyncio.CancelledError):
            await task


app = App(name="automatron")
app.command(camera_main, name="camera")
app.command(executor_main, name="executor")
app.command(probe_main, name="probe")


@app.command(name="mcp")
def main() -> None:
    """Run the MCP server from environment configuration."""
    logging.basicConfig(level=logging.INFO)
    try:
        port = int(os.environ.get("MCP_PORT", str(DEFAULT_MCP_PORT)))
    except ValueError as exc:
        msg = "MCP_PORT must be an integer"
        raise ValueError(msg) from exc
    transport = os.environ.get("MCP_TRANSPORT", DEFAULT_MCP_TRANSPORT)
    if transport not in ("http", "stdio"):
        msg = "MCP_TRANSPORT must be 'http' or 'stdio'"
        raise ValueError(msg)
    bridge = bridge_from_env()
    logging.getLogger(__name__).info("bridge %s:%s", bridge.host, bridge.port)
    configure(bridge)
    agent.conversation._REGISTRY.update(agents_from_env())  # noqa: SLF001
    prompt_agent.conversation  # noqa: B018  # register the agent prompts
    anyio.run(
        _run,
        bridge,
        os.environ.get("MCP_HOST", DEFAULT_MCP_HOST),
        port,
        transport,
    )
