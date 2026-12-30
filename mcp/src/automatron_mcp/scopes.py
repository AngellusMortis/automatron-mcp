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
    await server.notify_tools_changed()
    await server.notify_prompts_changed()
