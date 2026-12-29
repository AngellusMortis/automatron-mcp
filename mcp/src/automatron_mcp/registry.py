"""
Global registry of tools and prompts, populated by ``@register``.

Every tool and prompt function is decorated once, at import, with
``@register(scope=..., always_enabled=...)``. The decorator records
the function in ``REGISTRY`` keyed by its operation name and returns
the function unchanged, so nothing is added to the server until
``scopes.set_tools`` runs. ``set_tools`` reads each entry's
``enabled`` flag to decide whether to ``add_tool`` or ``remove_tool``.
"""

from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass
from enum import StrEnum
from typing import Any, Literal, TypeVar

from fastmcp.prompts.function_prompt import PromptMeta
from fastmcp.tools.function_tool import ToolMeta

F = TypeVar("F", bound=Callable[..., Any])


class Scope(StrEnum):
    """The scopes a tool or prompt belongs to. ``read`` cannot be disabled."""

    ADMIN = "admin"
    AGENT = "agent"
    PLAYER = "player"
    READ = "read"
    WRITE = "write"


@dataclass
class RegistryEntry[F: Callable[..., Any]]:
    """One registered tool or prompt, with its live visibility state."""

    operation: str
    scope: Scope
    always_enabled: bool
    enabled: bool
    kind: Literal["tool", "prompt"]
    fn: F


# Keyed by operation name (the function name). ``enabled`` starts
# False: nothing is on the server until ``set_tools`` adds it.
REGISTRY: dict[str, RegistryEntry[Callable[..., Any]]] = {}


def register(
    *,
    scope: Scope,
    always_enabled: bool = False,
    kind: Literal["tool", "prompt"] = "tool",
) -> Callable[[F], F]:
    """
    Record a tool or prompt function in the registry, unchanged.

    Parameters
    ----------
    scope : Scope
        The scope the function belongs to.
    always_enabled : bool, optional
        Whether the function is always on the server, regardless of
        connection or scope settings. The three connection tools
        (``automatron_ping``, ``server_status``, ``health``) use this.
    kind : Literal["tool", "prompt"], optional
        Whether the function is a tool or a prompt.

    Returns
    -------
    Callable[[F], F]
        A decorator that records the function and returns it.

    """

    def decorator(fn: F) -> F:
        name = fn.__name__  # type: ignore[ty:missing-attribute]  # F is a function
        REGISTRY[name] = RegistryEntry(
            operation=name,
            scope=scope,
            always_enabled=always_enabled,
            enabled=False,
            kind=kind,
            fn=fn,
        )
        # Default FastMCP metadata, so ``scopes.set_tools`` can add the
        # function even before ``auth.set_auth`` stamps a scope check.
        fn.__fastmcp__ = (  # type: ignore[ty:missing-attribute]
            PromptMeta() if kind == "prompt" else ToolMeta()
        )
        return fn

    return decorator
