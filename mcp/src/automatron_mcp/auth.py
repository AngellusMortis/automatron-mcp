"""Static Bearer token auth: env parsing, resolution, FastMCP wiring."""

from __future__ import annotations

import hmac
import json
import logging
import os
import re
import secrets
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from typing import Any, override

from fastmcp.prompts.function_prompt import PromptMeta
from fastmcp.server.auth import AccessToken, TokenVerifier
from fastmcp.tools.function_tool import ToolMeta

from .registry import REGISTRY, Scope
from .server import server

log = logging.getLogger(__name__)

ALL_SCOPES: frozenset[Scope] = frozenset(Scope)
READ_ONLY: frozenset[Scope] = frozenset({Scope.READ})
# Local-dev default: the compose `mcp` service and `just mcp` set this
# as MCP_AUTH_TOKEN, and the client commands (executor, probe, camera)
# send it as the Bearer token, so local development works out of the box.
DEFAULT_TEST_TOKEN = "test123"  # noqa: S105  # local-dev default, not a secret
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


@dataclass
class UserToken:
    """One in-memory user token minted by the heartbeat."""

    username: str
    token: str
    scopes: frozenset[Scope]
    expiration: datetime

    def expired(self, now: datetime | None = None) -> bool:
        """Whether ``expiration`` has passed."""
        return (now or datetime.now(UTC)) >= self.expiration


class UserTokenStore:
    """In-memory user tokens: one active token per username."""

    def __init__(self, expiration: timedelta) -> None:
        self._expiration = expiration
        self._tokens: dict[str, UserToken] = {}

    @property
    def expiration(self) -> timedelta:
        """Lifetime of a minted token."""
        return self._expiration

    def mint(
        self, username: str, scopes: set[Scope], now: datetime | None = None
    ) -> UserToken:
        """
        Mint a new token for ``username``, replacing any old one.

        ``read`` is always granted. ``now`` defaults to the current
        UTC time; tests pass a fixed value.

        Returns
        -------
        UserToken
            The minted token, with its expiration.

        """
        issued = now or datetime.now(UTC)
        user_token = UserToken(
            username=username,
            token=secrets.token_urlsafe(32),
            scopes=frozenset(scopes | {Scope.READ}),
            expiration=issued + self._expiration,
        )
        self._tokens[username] = user_token
        return user_token

    def resolve(self, candidate: str, now: datetime | None = None) -> UserToken | None:
        """Return the live user token matching ``candidate``, or ``None``."""
        for username, user_token in list(self._tokens.items()):
            if user_token.expired(now):
                del self._tokens[username]
                continue
            if hmac.compare_digest(user_token.token, candidate):
                return user_token
        return None

    def tokens(self) -> list[Token]:
        """Live user tokens as plain ``Token`` entries, for the verifier."""
        now = datetime.now(UTC)
        for username in list(self._tokens):
            if self._tokens[username].expired(now):
                del self._tokens[username]
        return [
            Token(
                token=user_token.token,
                scopes=user_token.scopes,
                name=user_token.username,
            )
            for user_token in self._tokens.values()
        ]

    def purge(self, now: datetime | None = None) -> None:
        """Delete every expired token."""
        moment = now or datetime.now(UTC)
        for username in list(self._tokens):
            if self._tokens[username].expired(moment):
                del self._tokens[username]


def user_token_expiration_from_env(
    environ: dict[str, str] | os._Environ[str] | None = None,
) -> timedelta:
    """
    Parse ``MCP_USER_AUTH_TOKEN_EXPIRATION`` (timedelta string or seconds).

    Defaults to 8 hours. A bare number is seconds; otherwise a
    sequence of ``<number><unit>`` parts, where units are ``s``,
    ``m``, ``h`` and ``d`` (e.g. ``8h``, ``1h30m``).

    Returns
    -------
    timedelta
        The parsed lifetime.

    Raises
    ------
    ValueError
        If the value is neither seconds nor a sequence of units.

    """
    env = os.environ if environ is None else environ
    raw = env.get("MCP_USER_AUTH_TOKEN_EXPIRATION", "").strip()
    if not raw:
        return timedelta(hours=8)
    if raw.isdigit():
        return timedelta(seconds=int(raw))
    total = timedelta()
    for amount, unit in re.findall(r"(\d+)([smhd])", raw):
        if unit == "s":
            total += timedelta(seconds=int(amount))
        elif unit == "m":
            total += timedelta(minutes=int(amount))
        elif unit == "h":
            total += timedelta(hours=int(amount))
        else:
            total += timedelta(days=int(amount))
    if total == timedelta():
        msg = f"MCP_USER_AUTH_TOKEN_EXPIRATION must be seconds or like 8h: {raw!r}"
        raise ValueError(msg)
    return total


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


def client_token_from_env(
    environ: dict[str, str] | os._Environ[str] | None = None,
) -> str:
    """
    Resolve the Bearer token the client commands send.

    ``MCP_AUTH_TOKEN`` when set, else the local-dev default.

    Parameters
    ----------
    environ : dict[str, str] | None, optional
        Environment mapping to read; defaults to ``os.environ``.

    Returns
    -------
    str
        The token to send as ``Authorization: Bearer <token>``.

    """
    env = os.environ if environ is None else environ
    return env.get("MCP_AUTH_TOKEN") or DEFAULT_TEST_TOKEN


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
    """FastMCP ``TokenVerifier`` over static tokens plus live user tokens."""

    def __init__(
        self, tokens: list[Token], user_store: UserTokenStore | None = None
    ) -> None:
        super().__init__()
        self._tokens = tokens
        self._user_store = user_store

    @override
    async def verify_token(self, token: str) -> AccessToken | None:
        """Resolve ``token`` to an ``AccessToken``, or ``None``."""
        if self._user_store is not None:
            matched_user = self._user_store.resolve(token)
            if matched_user is not None:
                return AccessToken(
                    token=token,
                    client_id=matched_user.username,
                    scopes=sorted(s.value for s in matched_user.scopes),
                )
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


def set_auth(
    tokens: list[Token] | None, user_store: UserTokenStore | None = None
) -> None:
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
    user_store : UserTokenStore | None, optional
        Live user tokens, checked before the static list.

    """
    for entry in REGISTRY.values():
        if entry.always_enabled:
            continue
        if entry.kind == "tool":
            entry.fn.__fastmcp__ = ToolMeta(  # type: ignore[ty:missing-attribute]
                auth=_require_scope(entry.scope) if tokens is not None else None,
                description=entry.description,
            )
        else:
            entry.fn.__fastmcp__ = PromptMeta(  # type: ignore[ty:missing-attribute]
                auth=_require_scope(entry.scope) if tokens is not None else None,
                description=entry.description,
            )
    # Force ``scopes.set_tools`` to re-add every entry with the new
    # metadata, even when the desired visibility did not change.
    for entry in REGISTRY.values():
        if not entry.always_enabled:
            entry.enabled = False
    if tokens is None:
        server.auth = None
    else:
        server.auth = BearerTokenVerifier(tokens, user_store)
