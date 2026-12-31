"""CLI: build the bridge from the environment and run the server."""

from __future__ import annotations

import asyncio
import contextlib
import logging
import os
from pathlib import Path

import anyio
from cyclopts import App

from automatron_mcp.agents import agents_from_env
from automatron_mcp.auth import (
    AUTH_DISABLED_WARNING,
    UserTokenStore,
    auth_disabled,
    auth_from_env,
    set_auth,
    user_token_expiration_from_env,
)
from automatron_mcp.bridge import Bridge
from automatron_mcp.cli.camera import main as camera_main
from automatron_mcp.cli.executor import main as executor_main
from automatron_mcp.cli.probe import main as probe_main
from automatron_mcp.registry import Scope
from automatron_mcp.server import configure, invoke, register_skills, server
from automatron_mcp.types import (
    PollResult,
    QueueMessage,
    ReturnUserTokenResult,
    ScopeEnabledResult,
)

# PEP 690 lazy imports: deferred until main() touches them, so the
# scope leaf modules (and the agent registry) load only when the CLI
# runs, not at import. `scopes` registers everything from them once
# RCON connects; nothing registers on import.
lazy from automatron_mcp import prompts, tools  # register leaf modules
lazy from automatron_mcp.scopes import capture_http_managers, set_tools, sync
lazy from automatron_mcp.tools.agent import conversation as agent_conversation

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


async def enabled_scopes() -> set[Scope]:
    """
    Probe every scope's ``*_enabled`` operation and return the enabled ones.

    Probe failures are swallowed: a scope whose probe fails is left
    out, and the next heartbeat re-probes it. ``read`` is not probed:
    ``set_tools`` always adds it.

    Returns
    -------
    set[Scope]
        The scopes whose probe reported ``enabled``.

    """
    enabled: set[Scope] = set()
    for scope in Scope:
        if scope is Scope.READ:
            continue
        try:
            result = await invoke(f"{scope.value}_enabled", model=ScopeEnabledResult)
        except Exception:  # noqa: BLE001, S112  # probe failure: leave scope out
            continue
        if result.enabled:
            enabled.add(scope)
    return enabled


async def _apply_create_user_token(message: object) -> None:
    """Mint a user token and push it back to the mod."""
    assert isinstance(message, QueueMessage)  # noqa: S101
    payload = message.payload
    username = payload.get("username", "")
    if not username:
        return
    scopes = {
        Scope(value)
        for value in payload.get("scopes", [])
        if value in {s.value for s in Scope}
    }
    store = _USER_TOKENS
    user_token = store.mint(username, scopes)
    expiration = user_token.expiration.strftime("%Y-%m-%dT%H:%M:%SZ")
    await invoke(
        "return_user_token",
        {
            "username": username,
            "token": user_token.token,
            "expiration": expiration,
        },
        model=ReturnUserTokenResult,
    )


# In-memory user tokens, minted from ``create_user_token`` queue
# events. Lost on restart, by design.
_USER_TOKENS = UserTokenStore(user_token_expiration_from_env())


async def heartbeat(bridge: Bridge, *, ready: asyncio.Event | None = None) -> None:
    """
    Poll the game every few seconds on the event loop.

    A successful ``poll`` drains the mod's message queue: a
    ``scopes_changed`` message re-probes the scope settings and calls
    ``set_tools`` with the enabled scopes and ``connected=True``, a
    ``create_user_token`` message mints a user token and returns it
    via ``return_user_token``, and each message is acked after
    applying. A failed poll calls ``set_tools`` with
    ``connected=False``, leaving only the always-on connection tools.
    ``set_tools`` is idempotent, so a steady connection changes
    nothing.

    Parameters
    ----------
    bridge : Bridge
        Transport to poll; failures are swallowed.
    ready : asyncio.Event | None, optional
        Set after the first ``set_tools`` + ``sync()``, so callers
        can wait until tools exist before accepting connections.

    """
    log = logging.getLogger(__name__)
    probed = False
    while True:
        try:
            result = await invoke("poll", model=PollResult)
        except OSError, RuntimeError:
            set_tools(scopes=set(), connected=False)
        else:
            for message in result.messages:
                if message.type == "scopes_changed":
                    set_tools(scopes=await enabled_scopes(), connected=True)
                    probed = True
                elif message.type == "create_user_token":
                    await _apply_create_user_token(message)
                else:
                    log.debug("unknown queue message type %s", message.type)
                await bridge.call("ack", {"id": message.id})
            if not result.messages and not probed:
                set_tools(scopes=await enabled_scopes(), connected=True)
                probed = True
        if ready is not None and not ready.is_set():
            ready.set()
        await sync()
        await asyncio.sleep(HEARTBEAT_INTERVAL)


async def _run(bridge: Bridge, host: str, port: int, transport: str) -> None:
    """
    Run the server with the heartbeat task on the same loop.

    The transport is chosen by FastMCP: Streamable HTTP by default,
    stdio when ``transport`` is ``"stdio"``.
    """
    capture_http_managers()
    ready = asyncio.Event()
    task = asyncio.create_task(heartbeat(bridge, ready=ready))
    try:
        # Tools only exist once the first heartbeat iteration has
        # probed scopes and called set_tools; binding before that
        # lets clients call tools (e.g. execute_lua) that are not
        # registered yet.
        await ready.wait()
        if transport == "stdio":
            await server.run_stdio_async(show_banner=False)
        else:
            # Stateful: a session id + GET stream give `sync()` a channel
            # to push `list_changed` to legacy handshake clients; the
            # bridge lock still serializes RCON calls.
            await server.run_http_async(
                host=host,
                port=port,
                stateless_http=False,
                show_banner=False,
            )
    finally:
        task.cancel()
        with contextlib.suppress(asyncio.CancelledError):
            await task


app = App(name="automatron")
app.command(camera_main, name="camera")
app.command(executor_main, name="executor")
app.command(probe_main, name="probe")


def _configure_auth() -> None:
    """Wire static Bearer token auth, or fail when no token is set."""
    if auth_disabled():
        logging.getLogger(__name__).warning(AUTH_DISABLED_WARNING)
        set_auth(None)
        return
    tokens = auth_from_env()
    if not tokens:
        msg = (
            "No auth tokens configured: set MCP_AUTH_TOKEN, "
            "MCP_READ_AUTH_TOKEN or MCP_AUTH_TOKENS"
        )
        raise ValueError(msg)
    set_auth(tokens, _USER_TOKENS)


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
    # Touch the lazy imports so the tool and prompt leaf modules
    # register in REGISTRY before the heartbeat calls set_tools.
    prompts.agent  # noqa: B018  # noqa: F401
    prompts.read  # noqa: B018  # noqa: F401
    tools  # noqa: B018
    _configure_auth()
    configure(bridge)
    register_skills()
    # Seed the agent registry the conversation tools read; the
    # heartbeat registers every scope once RCON answers a poll.
    agent_conversation._REGISTRY.update(agents_from_env())  # noqa: SLF001
    anyio.run(
        _run,
        bridge,
        os.environ.get("MCP_HOST", DEFAULT_MCP_HOST),
        port,
        transport,
    )
