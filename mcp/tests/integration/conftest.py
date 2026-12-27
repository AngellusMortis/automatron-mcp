"""Fixtures for the e2e tier: the MCP server over stdio, a real server
over RCON.

The server is started by `just test e2e` (`.bin/test`), which runs
`docker compose --profile server up -d` first. The tests spawn
`automatron-mcp` and talk MCP JSON-RPC to it, so the whole chain —
client → MCP server → Bridge → RCON → mod — is exercised, not just
`Bridge` in isolation.
"""

from __future__ import annotations

import asyncio
import json
import os
import threading
import time
from collections.abc import Callable, Coroutine, Iterator
from typing import Any

import pytest
from mcp.client import Client
from mcp.client.stdio import StdioServerParameters
from mcp.types import CallToolResult, TextContent

CallTool = Callable[..., dict[str, Any]]


class MCPClient:
    """Sync wrapper over one MCP session: `call` a tool, `list_tools`."""

    def __init__(self, loop: asyncio.AbstractEventLoop) -> None:
        self._loop = loop
        self._client: Client | None = None

    def _submit[T](self, coro: Coroutine[Any, Any, T]) -> T:
        return asyncio.run_coroutine_threadsafe(coro, self._loop).result(timeout=120)

    def bind(self, client: Client) -> None:
        self._client = client

    def call(self, name: str, **arguments: Any) -> dict[str, Any]:  # noqa: ANN401
        async def _call() -> dict[str, Any]:
            assert self._client is not None
            response = await self._client.call_tool(name, arguments)
            assert isinstance(response, CallToolResult), response
            assert not response.is_error, response.content[0]
            first = response.content[0]
            assert isinstance(first, TextContent), first
            text = first.text
            # execute_lua returns raw RCON text, not JSON.
            return {"raw": text} if name == "execute_lua" else json.loads(text)

        return self._submit(_call())

    def list_tools(self) -> list[dict[str, Any]]:
        async def _list() -> list[dict[str, Any]]:
            assert self._client is not None
            result = await self._client.list_tools()
            return [{"name": t.name} for t in result.tools]

        return self._submit(_list())


def wait_for(
    predicate: Callable[[], bool], timeout: float = 30.0, interval: float = 0.5
) -> None:
    """Poll `predicate()` until it returns True, or raise on timeout."""
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(interval)
    msg = "timed out waiting for condition"
    raise AssertionError(msg)


# Reset the world before every test: destroy everything but the agent,
# clear its inventory, and teleport it home. The map is deterministic
# (fixed seed, fresh save per server start), so this makes each test
# see the same starting world regardless of what earlier tests did.
RESET = (
    "local a = remote.call('automatron-mcp', 'get_agent'); "
    "for _, e in ipairs(game.surfaces.nauvis.find_entities_filtered{}) do "
    "if e ~= a and e.valid then e.destroy() end end; "
    "a.get_main_inventory().clear(); "
    "a.teleport({x = 0, y = 0}, game.surfaces.nauvis)"
)


@pytest.fixture(scope="module")
def mcp() -> Iterator[MCPClient]:
    """Return a `tool(name, **arguments)` helper over one MCP session.

    The MCP server runs as a subprocess (`automatron-mcp`) on a
    persistent event-loop thread, so the whole module shares one
    connection instead of paying a spawn per test.
    """
    host = os.environ.get("FACTORIO_RCON_HOST", "127.0.0.1")
    port = os.environ.get("FACTORIO_RCON_PORT", "27015")
    password = os.environ.get("FACTORIO_RCON_PASSWORD", "test-password")
    params = StdioServerParameters(
        command="uv",
        args=["run", "--project", "mcp", "--no-sync", "automatron-mcp"],
        env={
            "FACTORIO_RCON_HOST": host,
            "FACTORIO_RCON_PORT": port,
            "FACTORIO_RCON_PASSWORD": password,
            "PATH": os.environ["PATH"],
        },
    )
    loop = asyncio.new_event_loop()
    ready = asyncio.Event()
    stop = asyncio.Event()
    holder = MCPClient(loop)

    async def session() -> None:
        async with Client(params) as client:
            holder.bind(client)
            ready.set()
            await stop.wait()

    def _run_loop() -> None:
        asyncio.set_event_loop(loop)
        loop.run_until_complete(session())

    thread = threading.Thread(target=_run_loop, daemon=True)
    thread.start()
    asyncio.run_coroutine_threadsafe(ready.wait(), loop).result(timeout=30)
    yield holder
    loop.call_soon_threadsafe(stop.set)
    thread.join(timeout=10)
    # An unclosed loop leaks its self-pipe socketpair (and warns under
    # devmode); close it once the session has drained.
    loop.close()


@pytest.fixture(autouse=True)
def reset_world(mcp: MCPClient) -> None:
    mcp.call("execute_lua", code=RESET)
