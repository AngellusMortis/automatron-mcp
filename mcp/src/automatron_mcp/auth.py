"""Static Bearer token auth: env parsing, resolution, FastMCP wiring."""

from __future__ import annotations

import hmac
import json
import logging
import os
from dataclasses import dataclass
from typing import Any, override

from fastmcp.prompts.function_prompt import PromptMeta
from fastmcp.server.auth import AccessToken, TokenVerifier
from fastmcp.tools.function_tool import ToolMeta

from .registry import REGISTRY, Scope
from .server import server

log = logging.getLogger(__name__)

ALL_SCOPES: frozenset[Scope] = frozenset(Scope)
READ_ONLY: frozenset[Scope] = frozenset({Scope.READ})
AUTH_DISABLED_WARNING = (
    "AUTH DISABLED: Do not expose the MCP over the public Internet "
    "with no authentication."
)


@dataclass(frozen=True)
class Token:
    """One static Bearer token and the scopes it may use."""

    token: str
    scopes: frozenset[Scope]
    name: str | None = None


def resolve(tokens: list[Token], candidate: str) -> Token | None:
    """Return the token matching ``candidate``, or ``None``."""
    for token in tokens:
        if hmac.compare_digest(token.token, candidate):
            return token
    return None


def _parse_scopes(raw: Any, *, where: str) -> frozenset[Scope]:  # noqa: ANN401
    if not isinstance(raw, list):
        msg = f"{where}: scopes must be a list"
        raise TypeError(msg)
    scopes: set[Scope] = set()
    for item in raw:
        if not isinstance(item, str) or item not in {s.value for s in Scope}:
            msg = f"{where}: unknown scope {item!r}"
            raise ValueError(msg)
        scopes.add(Scope(item))
    return frozenset(scopes)


def _parse_entry(raw: Any, *, where: str) -> Token:  # noqa: ANN401
    if not isinstance(raw, dict):
        msg = f"{where}: each entry must be an object"
        raise TypeError(msg)
    token = raw.get("token")
    if not isinstance(token, str) or not token:
        msg = f"{where}: token is required and non-empty"
        raise ValueError(msg)
    name = raw.get("name")
    if name is not None and not isinstance(name, str):
        msg = f"{where}: name must be a string"
        raise ValueError(msg)
    return Token(
        token=token,
        scopes=_parse_scopes(raw.get("scopes"), where=where),
        name=name,
    )


def _check_duplicates(tokens: list[Token]) -> None:
    seen: dict[str, frozenset[Scope]] = {}
    for token in tokens:
        if token.token in seen and seen[token.token] != token.scopes:
            msg = f"duplicate token {token.token!r} with different scopes"
            raise ValueError(msg)
        seen[token.token] = token.scopes


def auth_from_env(
    environ: dict[str, str] | os._Environ[str] | None = None,
) -> list[Token]:
    """
    Parse the static tokens from the environment.

    Parameters
    ----------
    environ : dict[str, str] | None, optional
        Environment mapping to read; defaults to ``os.environ``.

    Returns
    -------
    list[Token]
        Tokens in definition order: ``MCP_AUTH_TOKEN``,
        ``MCP_READ_AUTH_TOKEN``, then ``MCP_AUTH_TOKENS`` in array order.
        Empty-string variables are treated as unset.

    Raises
    ------
    ValueError
        If ``MCP_AUTH_TOKENS`` is not a JSON array, an entry is missing
        its ``token``, names an unknown scope, or a duplicate token
        carries different scopes.

    """
    env = os.environ if environ is None else environ
    tokens: list[Token] = []
    full = env.get("MCP_AUTH_TOKEN", "")
    if full:
        tokens.append(Token(token=full, scopes=ALL_SCOPES))
    read_only = env.get("MCP_READ_AUTH_TOKEN", "")
    if read_only:
        tokens.append(Token(token=read_only, scopes=READ_ONLY))
    raw = env.get("MCP_AUTH_TOKENS", "")
    if raw:
        try:
            parsed = json.loads(raw)
        except json.JSONDecodeError as exc:
            msg = "MCP_AUTH_TOKENS must be a JSON array"
            raise ValueError(msg) from exc
        if not isinstance(parsed, list):
            msg = "MCP_AUTH_TOKENS must be a JSON array"
            raise ValueError(msg)
        for index, entry in enumerate(parsed):
            tokens.append(_parse_entry(entry, where=f"MCP_AUTH_TOKENS[{index}]"))
    _check_duplicates(tokens)
    return tokens


def auth_disabled(environ: dict[str, str] | os._Environ[str] | None = None) -> bool:
    """
    Whether ``MCP_AUTH_DISABLED`` is ``true`` (case-insensitive).

    Parameters
    ----------
    environ : dict[str, str] | None, optional
        Environment mapping to read; defaults to ``os.environ``.

    Returns
    -------
    bool
        True only when the variable is set to ``true``.

    """
    env = os.environ if environ is None else environ
    return env.get("MCP_AUTH_DISABLED", "").strip().lower() == "true"


class BearerTokenVerifier(TokenVerifier):
    """FastMCP ``TokenVerifier`` over a static token list."""

    def __init__(self, tokens: list[Token]) -> None:
        super().__init__()
        self._tokens = tokens

    @override
    async def verify_token(self, token: str) -> AccessToken | None:
        """Resolve ``token`` to an ``AccessToken``, or ``None``."""
        matched = resolve(self._tokens, token)
        if matched is None:
            return None
        return AccessToken(
            token=token,
            client_id=matched.name or "static",
            scopes=sorted(s.value for s in matched.scopes),
        )


def _require_scope(scope: Scope) -> Any:  # noqa: ANN401
    # AuthCheck protocol: callable taking AuthContext, returning bool.
    def check(ctx: Any) -> bool:  # noqa: ANN401
        return ctx.token is not None and scope.value in set(ctx.token.scopes)

    return check


def set_auth(tokens: list[Token] | None) -> None:
    """
    Wire per-tool scope gates onto the server, or clear them.

    With tokens, every registry entry gets a component-level ``auth``
    check requiring its scope in the request token's scope set.
    ``always_enabled`` entries get no check: they report connection
    state and stay visible to every authenticated token. With
    ``tokens=None`` (auth disabled) every check is cleared.

    Parameters
    ----------
    tokens : list[Token] | None
        The static token list, or ``None`` when auth is disabled.

    """
    for entry in REGISTRY.values():
        if entry.always_enabled:
            continue
        if entry.kind == "tool":
            entry.fn.__fastmcp__ = ToolMeta(  # type: ignore[ty:missing-attribute]
                auth=_require_scope(entry.scope) if tokens is not None else None
            )
        else:
            entry.fn.__fastmcp__ = PromptMeta(  # type: ignore[ty:missing-attribute]
                auth=_require_scope(entry.scope) if tokens is not None else None
            )
    # Force ``scopes.set_tools`` to re-add every entry with the new
    # metadata, even when the desired visibility did not change.
    for entry in REGISTRY.values():
        if not entry.always_enabled:
            entry.enabled = False
    if tokens is None:
        server.auth = None
    else:
        server.auth = BearerTokenVerifier(tokens)
