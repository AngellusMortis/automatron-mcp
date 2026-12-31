"""
Scope gating: the single ``set_tools`` entry point.

``set_tools`` walks the registry and, for each entry, decides whether
it belongs on the server:

- ``always_enabled`` entries are always on the server, regardless of
  ``scopes`` or ``connected``.
- ``read`` entries are always on when connected, whatever ``scopes``
  says: the ``read`` scope cannot be disabled.
- Every other entry is on only when its scope is in ``scopes`` and
  ``connected`` is true.

An entry's ``enabled`` flag tracks its current state, so a call that
changes nothing does nothing: ``add_tool``/``remove_tool`` (and the
prompt equivalents) only run when the state flips.
"""

from __future__ import annotations

import contextlib
import logging
from typing import Any
lazy from collections.abc import Callable

from fastmcp.server.http import FastMCPStreamableHTTPSessionManager
from fastmcp.server.low_level import LowLevelServer
from mcp import types as mcp_types
from mcp.shared.message import SessionMessage

from automatron_mcp.registry import REGISTRY, RegistryEntry, Scope
from automatron_mcp.server import server

log = logging.getLogger(__name__)


def _should_be_enabled(
    entry: RegistryEntry[Callable[..., Any]],
    scopes: set[Scope],
    *,
    connected: bool,
) -> bool:
    if entry.always_enabled:
        return True
    if entry.scope is Scope.READ:
        return connected
    if entry.scope is Scope.AGENT and Scope.CHAT not in scopes:
        return False
    return connected and entry.scope in scopes


def _apply(entry: RegistryEntry[Callable[..., Any]], *, enabled: bool) -> None:
    """Add or remove one entry, only when its state actually flips."""
    if entry.enabled == enabled:
        return
    entry.enabled = enabled
    if entry.kind == "prompt":
        with contextlib.suppress(KeyError):
            server.local_provider.remove_prompt(entry.operation)
        if enabled:
            server.add_prompt(entry.fn)
        return
    with contextlib.suppress(KeyError):
        server.local_provider.remove_tool(entry.operation)
    if enabled:
        server.add_tool(entry.fn)


def set_tools(*, scopes: set[Scope], connected: bool) -> None:
    """
    Reconcile the server's tools and prompts with the desired state.

    Parameters
    ----------
    scopes : set[Scope]
        Scopes the mod has enabled. ``read`` is added inside, so
        callers cannot disable it by omission.
    connected : bool
        Whether RCON is secured. When false, only ``always_enabled``
        entries stay on the server.

    """
    scopes = scopes | {Scope.READ}
    for entry in REGISTRY.values():
        _apply(entry, enabled=_should_be_enabled(entry, scopes, connected=connected))
    log.debug(
        "set_tools: scopes=%s connected=%s enabled=%d/%d",
        sorted(s.value for s in scopes),
        connected,
        sum(entry.enabled for entry in REGISTRY.values()),
        len(REGISTRY),
    )


async def sync() -> None:
    """Notify clients that the tool and prompt lists may have changed."""
    # ``notify_*`` publishes to the ``subscriptions/listen`` bus, which only
    # modern (2026-07-28) clients opening a listen stream receive. Legacy
    # handshake clients (e.g. FastMCP 4.2.11 over HTTP/stdio) instead need
    # ``notifications/*/list_changed`` on their standing session, so push
    # those too when a stateful HTTP manager exists.
    await server.notify_tools_changed()
    await server.notify_prompts_changed()
    methods = (
        "notifications/tools/list_changed",
        "notifications/prompts/list_changed",
    )
    for transport in _http_transports():
        for method in methods:
            with contextlib.suppress(
                Exception
            ):  # stale session: next request recreates it
                await _push(transport._write_stream, method)  # noqa: SLF001
    for stream in _STDIO_STREAMS:
        for method in methods:
            with contextlib.suppress(Exception):  # closed: next connection recreates it
                await _push(stream, method)


# The HTTP app builds its session manager inside its lifespan closure,
# so capture each one as it is constructed.
_MANAGERS: list[Any] = []
_STDIO_STREAMS: list[Any] = []


def capture_http_managers() -> None:
    """Record every stateful HTTP session manager as it is built."""
    original = FastMCPStreamableHTTPSessionManager.__init__

    def wrapped(self: Any, *args: Any, **kwargs: Any) -> None:  # noqa: ANN401
        original(self, *args, **kwargs)
        _MANAGERS.append(self)

    FastMCPStreamableHTTPSessionManager.__init__ = wrapped  # type: ignore[method-assign]
    # stdio has no session manager: capture its write stream instead.
    run_original = LowLevelServer.run

    async def run_wrapped(
        self: Any,  # noqa: ANN401
        read_stream: Any,  # noqa: ANN401
        write_stream: Any,  # noqa: ANN401
        *args: Any,  # noqa: ANN401
        **kwargs: Any,  # noqa: ANN401
    ) -> None:
        _STDIO_STREAMS.append(write_stream)
        await run_original(self, read_stream, write_stream, *args, **kwargs)

    LowLevelServer.run = run_wrapped  # type: ignore[method-assign]


def _http_transports() -> list[Any]:
    """Stateful HTTP transports with a live write stream, if any."""
    transports: list[Any] = []
    for manager in _MANAGERS:
        transports.extend(
            t
            for t in list(manager._server_instances.values())  # noqa: SLF001
            if t._write_stream is not None  # noqa: SLF001
        )
    return transports


async def _push(stream: Any, method: str) -> None:  # noqa: ANN401
    notification = mcp_types.JSONRPCNotification(
        jsonrpc="2.0", method=method, params=None
    )
    await stream.send(SessionMessage(notification))
