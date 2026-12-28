"""Fixtures for the e2e tier: the MCP server over Streamable HTTP, a real
server over RCON.

The server is started by `just test e2e` (`.bin/test`), which runs
`docker compose --profile server up -d` first. The tests spawn
`automatron-mcp` and talk MCP JSON-RPC to it, so the whole chain —
client → MCP server → Bridge → RCON → mod — is exercised, not just
`Bridge` in isolation.

One task owns the whole session: it spawns the server, enters the
client, runs every test's coroutine, and exits the client — all in
one task, so anyio's cancel scope exits in the task it entered in.
The fixture hands coroutines to that task through a queue.
"""

from __future__ import annotations

import asyncio
import json
import os
from collections.abc import Awaitable, Callable, Iterator
from typing import Any

import pytest
from mcp.client import Client
from mcp.types import CallToolResult, TextContent


async def _call_tool(
    client: Client,
    name: str,
    **arguments: Any,  # noqa: ANN401
) -> dict[str, Any]:
    """Call one tool and return its parsed JSON result."""
    response = await client.call_tool(name, arguments)
    assert isinstance(response, CallToolResult), response
    assert not response.is_error, response.content[0]
    first = response.content[0]
    assert isinstance(first, TextContent), first
    # execute_lua returns raw RCON text, not JSON.
    return {"raw": first.text} if name == "execute_lua" else json.loads(first.text)


# a job is (coroutine factory, future to resolve), or None to shut down
Job = tuple[Callable[..., Awaitable[Any]], asyncio.Future[Any]] | None


async def _serve(jobs: asyncio.Queue[Job], client: Client) -> None:
    """Run each job on the session task until a shutdown job arrives."""
    while True:
        job = await jobs.get()
        if job is None:
            return
        factory, future = job
        try:
            future.set_result(await factory(client))
        except BaseException as exc:  # noqa: BLE001
            future.set_exception(exc)


async def _run_session(
    mcp_port: int,
    env: dict[str, str],
    ready: asyncio.Event,
    jobs: asyncio.Queue[Job],
) -> None:
    """Own the whole session in one task: spawn, connect, serve, exit."""
    server = await asyncio.create_subprocess_exec(
        "mcp/.venv/bin/automatron-mcp",
        env=env,
    )
    try:
        # retry until the server binds, but not forever: the subprocess
        # is still starting, and a dead one must fail fast
        deadline = asyncio.get_running_loop().time() + 5
        while True:
            try:
                async with Client(f"http://127.0.0.1:{mcp_port}/mcp") as client:
                    ready.set()
                    await _serve(jobs, client)
            except Exception:  # retry until the server binds
                if asyncio.get_running_loop().time() > deadline:
                    raise
                await asyncio.sleep(0.25)
            else:
                break
    finally:
        if server.returncode is None:
            server.terminate()
        await server.wait()


class Session:
    """A sync handle that drives coroutines on the session task."""

    def __init__(
        self, loop: asyncio.AbstractEventLoop, jobs: asyncio.Queue[Job]
    ) -> None:
        self._loop = loop
        self._jobs = jobs

    def _run(self, factory: Callable[[Client], Awaitable[Any]]) -> Any:  # noqa: ANN401
        future: asyncio.Future[Any] = self._loop.create_future()
        self._loop.call_soon(self._jobs.put_nowait, (factory, future))
        return self._loop.run_until_complete(future)

    def call(
        self,
        name: str,
        **arguments: Any,  # noqa: ANN401
    ) -> dict[str, Any]:
        """Call one tool, driving the coroutine on the session task."""
        return self._run(lambda client: _call_tool(client, name, **arguments))

    def list_tools(self) -> list[Any]:
        """List the server's tools, driving the coroutine on the task."""
        return self._run(lambda client: client.list_tools()).tools

    def pause(self, seconds: float) -> None:
        """Sleep on the session task, not the test thread."""
        self._run(lambda _client: asyncio.sleep(seconds))


# Reset the world before every test: destroy everything but the agent,
# clear its inventory, and teleport it home. The map is deterministic
# (fixed seed, fresh save per server start), so this makes each test
# see the same starting world regardless of what earlier tests did.
RESET = (
    "local a = remote.call('automatron-mcp', 'get_agent'); "
    "for _, e in ipairs(game.surfaces.nauvis.find_entities_filtered{}) do "
    "if e ~= a and e.valid and e.type ~= 'resource' and e.type ~= 'tree' "
    "then e.destroy() end end; "
    "a.get_main_inventory().clear(); "
    "a.teleport({x = 0, y = 0}, game.surfaces.nauvis)"
)


@pytest.fixture(scope="session")
def mcp() -> Iterator[Session]:
    """One MCP session for the whole run, on one task and one loop.

    The server runs as a subprocess (`automatron-mcp`) and the client
    connects over Streamable HTTP, so the whole chain — client → MCP
    server → Bridge → RCON → mod — is exercised, not just `Bridge` in
    isolation.
    """
    mcp_port = int(os.environ.get("MCP_PORT", "8000"))
    env = {
        "FACTORIO_RCON_HOST": os.environ.get("FACTORIO_RCON_HOST", "127.0.0.1"),
        "FACTORIO_RCON_PORT": os.environ.get("FACTORIO_RCON_PORT", "27015"),
        "FACTORIO_RCON_PASSWORD": os.environ.get(
            "FACTORIO_RCON_PASSWORD", "test-password"
        ),
        "MCP_PORT": str(mcp_port),
        "PATH": os.environ["PATH"],
    }
    loop = asyncio.new_event_loop()
    ready = asyncio.Event()
    jobs: asyncio.Queue[Job] = asyncio.Queue()
    task = loop.create_task(_run_session(mcp_port, env, ready, jobs))
    try:
        loop.run_until_complete(ready.wait())
        yield Session(loop, jobs)
    finally:
        loop.call_soon(jobs.put_nowait, None)
        loop.run_until_complete(task)
        loop.close()


@pytest.fixture(autouse=True)
def reset_world(mcp: Session) -> None:
    mcp.call("execute_lua", code=RESET)
