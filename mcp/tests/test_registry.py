"""Tests for ``registry``: every entry's description names its scope."""

from __future__ import annotations

import asyncio
from collections.abc import Generator  # noqa: TC003  # used in annotation

import pytest
from fastmcp.utilities.docstring_parsing import parse_docstring

from automatron_mcp.auth import Token, set_auth
from automatron_mcp.registry import REGISTRY, Scope, register, scoped_description
from automatron_mcp.scopes import set_tools
from automatron_mcp.server import server


@pytest.fixture(autouse=True)
def _restore_server() -> Generator[None]:
    yield
    set_auth(None)
    set_tools(scopes=set(Scope), connected=True)


def test_every_entry_description_is_scoped() -> None:
    assert REGISTRY  # guard against empty collection
    for entry in REGISTRY.values():
        assert entry.description.startswith(f"Scope: {entry.scope.value}.")
        assert entry.description != f"Scope: {entry.scope.value}."
        # The docstring summary survives, prefixed by exactly one scope line.
        parsed = parse_docstring(entry.fn).description
        assert parsed is not None
        assert parsed in entry.description
        meta = entry.fn.__fastmcp__  # type: ignore[ty:missing-attribute]
        assert meta.description == entry.description


def test_scoped_description_prefixes_the_parsed_docstring() -> None:
    def _fn() -> None:
        """Do a thing.

        More detail.

        Returns
        -------
        None
            Nothing.
        """

    assert scoped_description(_fn, Scope.WRITE) == (
        "Scope: write.\n\nDo a thing.\n\nMore detail."
    )


def test_scoped_description_is_idempotent() -> None:
    def _fn() -> None:
        """Scope: write.

        Do a thing."""

    assert scoped_description(_fn, Scope.WRITE) == "Scope: write.\n\nDo a thing."


def test_register_stamps_meta_description() -> None:
    @register(scope=Scope.PLAYER)
    async def _probe() -> None:
        """Probe for tests."""

    assert _probe.__fastmcp__.description == "Scope: player.\n\nProbe for tests."  # type: ignore[ty:missing-attribute]
    REGISTRY.pop("_probe")


def test_set_auth_preserves_description() -> None:
    before = {name: entry.description for name, entry in REGISTRY.items()}
    set_auth([Token(token="full", scopes=frozenset(Scope))])  # noqa: S106
    for name, entry in REGISTRY.items():
        assert entry.fn.__fastmcp__.description == before[name]  # type: ignore[ty:missing-attribute]


def test_served_tools_and_prompts_carry_scope() -> None:
    set_auth(None)
    set_tools(scopes=set(Scope), connected=True)
    tools = asyncio.run(server.list_tools())
    prompts = asyncio.run(server.list_prompts())
    assert tools  # guard against empty collection
    assert prompts
    for tool in tools:
        entry = REGISTRY[tool.name]
        assert tool.description == entry.description
        assert tool.description.startswith(f"Scope: {entry.scope.value}.")
    for prompt in prompts:
        entry = REGISTRY[prompt.name]
        assert prompt.description == entry.description
        assert prompt.description.startswith(f"Scope: {entry.scope.value}.")
