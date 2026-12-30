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
from fastmcp.utilities.docstring_parsing import parse_docstring

F = TypeVar("F", bound=Callable[..., Any])


class Scope(StrEnum):
    """The scopes a tool or prompt belongs to. ``read`` cannot be disabled."""

    ADMIN = "admin"
    AGENT = "agent"
    CHAT = "chat"
    PLAYER = "player"
    READ = "read"
    WRITE = "write"


def scoped_description(fn: Callable[..., Any], scope: Scope) -> str:
    """
    Prefix a function's docstring description with its scope.

    The prefix is what an agent sees in ``tools/list``; without it a
    prompt like "you cannot use admin scoped tools" names nothing.

    Parameters
    ----------
    fn : Callable[..., Any]
        The tool or prompt function.
    scope : Scope
        The scope the function belongs to.

    Returns
    -------
    str
        The parsed docstring description, prefixed with
        ``Scope: <scope>.`` unless it already starts with it.

    """
    description = parse_docstring(fn).description or ""
    prefix = f"Scope: {scope.value}."
    if description.startswith(prefix):
        return description
    return f"{prefix}\n\n{description}" if description else prefix


@dataclass
class RegistryEntry[F: Callable[..., Any]]:
    """One registered tool or prompt, with its live visibility state."""

    operation: str
    scope: Scope
    always_enabled: bool
    enabled: bool
    kind: Literal["tool", "prompt"]
    fn: F
    description: str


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
        description = scoped_description(fn, scope)
        REGISTRY[name] = RegistryEntry(
            operation=name,
            scope=scope,
            always_enabled=always_enabled,
            enabled=False,
            kind=kind,
            fn=fn,
            description=description,
        )
        # Default FastMCP metadata, so ``scopes.set_tools`` can add the
        # function even before ``auth.set_auth`` stamps a scope check.
        # The description carries the scope, so ``tools/list`` names it.
        fn.__fastmcp__ = (  # type: ignore[ty:missing-attribute]
            PromptMeta(description=description)
            if kind == "prompt"
            else ToolMeta(description=description)
        )
        return fn

    return decorator
