"""Shared fixtures and helpers for the MCP unit tests."""

from __future__ import annotations

import asyncio
import struct
from typing import Any

import pytest
from pydantic import BaseModel

from automatron_mcp.server import configure, server


def packet(ident: int, kind: int, text: str) -> bytes:
    """Build one Source RCON packet."""
    data = struct.pack("<ii", ident, kind) + text.encode("utf-8") + b"\0\0"
    return struct.pack("<i", len(data)) + data


def sized_packet(size: int) -> bytes:
    """Build a packet header claiming ``size`` payload bytes."""
    return struct.pack("<i", size) + b"x" * size


class FakeConnection:
    """Scripted stream pair: serves packet bytes on read, records write."""

    def __init__(self, chunks: list[bytes], chunk_size: int | None = None) -> None:
        self._chunks = list(chunks)
        self._chunk_size = chunk_size
        self.sent: list[bytes] = []
        self.closed = False

    async def read(self, size: int) -> bytes:
        if not self._chunks:
            return b""
        chunk = self._chunks[0]
        if len(chunk) <= size and (
            self._chunk_size is None or len(chunk) <= self._chunk_size
        ):
            self._chunks.pop(0)
            return chunk
        take = size if self._chunk_size is None else min(size, self._chunk_size)
        self._chunks[0] = chunk[take:]
        return chunk[:take]

    def write(self, data: bytes) -> None:
        self.sent.append(data)

    async def drain(self) -> None:
        return None

    def close(self) -> None:
        self.closed = True

    async def wait_closed(self) -> None:
        return None


@pytest.fixture
def queue(monkeypatch: pytest.MonkeyPatch) -> list[FakeConnection]:
    """Patch ``asyncio.open_connection`` to hand out queued FakeConnections."""
    pending: list[FakeConnection] = []

    async def _open_connection(
        _host: str, _port: int, **_kw: object
    ) -> tuple[FakeConnection, FakeConnection]:
        conn = pending.pop(0)
        return conn, conn

    monkeypatch.setattr(asyncio, "open_connection", _open_connection)
    return pending


def fake(queue: list[FakeConnection], *chunks: bytes, **kw: Any) -> FakeConnection:  # noqa: ANN401
    """Queue one scripted connection and return it for send assertions."""
    conn = FakeConnection(list(chunks), **kw)
    queue.append(conn)
    return conn


class FakeBridge:
    """Records calls, returns a canned dict (or raises)."""

    def __init__(
        self,
        # dict[str, Any]: typing is handled by tools invoking the bridge.
        result: dict[str, Any] | None = None,
        error: Exception | None = None,
    ) -> None:
        self.calls: list[tuple[str, dict[str, Any] | None]] = []
        self.lua_calls: list[str] = []
        # FakeBridge returns a full envelope; tools validate its result.
        self.result = (
            result
            if result is not None
            else {
                "id": "req-1",
                "ok": True,
                "tick": 1,
                "result": {},
                "error": None,
            }
        )
        self.error = error

    async def call(
        self, operation: str, params: dict[str, Any] | None = None
    ) -> dict[str, Any]:
        self.calls.append((operation, params))
        if self.error is not None:
            raise self.error
        return self.result

    async def lua(self, code: str) -> str:
        self.lua_calls.append(code)
        return "lua-result"


# Register every scope (all enabled) so tool tests can call them.
# Nothing registers on import; this runs once, at collection, with a
# bridge configured so the scope probes answer.
import automatron_mcp.prompts  # noqa: E402, F401  # noqa: F401
import automatron_mcp.tools  # noqa: E402, F401
from automatron_mcp.registry import Scope  # noqa: E402
from automatron_mcp.scopes import set_tools  # noqa: E402

set_tools(scopes=set(Scope), connected=True)


def run_tool(bridge: FakeBridge, tool_name: str, **kwargs: Any) -> BaseModel:  # noqa: ANN401
    """Call one registered tool through the public ``FastMCP.call_tool``."""
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    result = asyncio.run(server.call_tool(tool_name, kwargs))
    assert not result.is_error
    assert result.structured_content is not None
    registered = asyncio.run(server.list_tools())
    model = next(t for t in registered if t.name == tool_name).return_type
    assert isinstance(model, type), model
    assert issubclass(model, BaseModel), model
    return model.model_validate(result.structured_content)
