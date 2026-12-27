"""Shared fixtures and helpers for the MCP unit tests."""

from __future__ import annotations

import asyncio
import socket
import struct
from collections import deque
from typing import Any, Self

import pytest
from mcp.types import CallToolResult, TextContent

from automatron_mcp import tools  # noqa: F401  # importing registers every tool module
from automatron_mcp.server import configure, server


def packet(ident: int, kind: int, text: str) -> bytes:
    """Build one Source RCON packet."""
    data = struct.pack("<ii", ident, kind) + text.encode("utf-8") + b"\0\0"
    return struct.pack("<i", len(data)) + data


def sized_packet(size: int) -> bytes:
    """Build a packet header claiming ``size`` payload bytes."""
    return struct.pack("<i", size) + b"x" * size


class FakeSocket:
    """Scripted socket: serves packet bytes on recv, records sendall."""

    def __init__(self, chunks: list[bytes], chunk_size: int | None = None) -> None:
        self._chunks = deque(chunks)
        self._chunk_size = chunk_size
        self.sent: list[bytes] = []
        self.closed = False

    def recv(self, size: int) -> bytes:
        if not self._chunks:
            return b""
        chunk = self._chunks[0]
        if len(chunk) <= size and (
            self._chunk_size is None or len(chunk) <= self._chunk_size
        ):
            self._chunks.popleft()
            return chunk
        take = size if self._chunk_size is None else min(size, self._chunk_size)
        self._chunks[0] = chunk[take:]
        return chunk[:take]

    def sendall(self, data: bytes) -> None:
        self.sent.append(data)

    def __enter__(self) -> Self:
        return self

    def __exit__(self, *_: object) -> None:
        self.closed = True


@pytest.fixture
def queue(monkeypatch: pytest.MonkeyPatch) -> list[FakeSocket]:
    """Patch ``socket.create_connection`` to hand out queued FakeSockets."""
    pending: list[FakeSocket] = []

    def _create_connection(_addr: tuple[str, int], **_kw: Any) -> FakeSocket:  # noqa: ANN401
        return pending.pop(0)

    monkeypatch.setattr(socket, "create_connection", _create_connection)
    return pending


def fake(queue: list[FakeSocket], *chunks: bytes, **kw: Any) -> FakeSocket:  # noqa: ANN401
    """Queue one scripted socket and return it for sendall assertions."""
    sock = FakeSocket(list(chunks), **kw)
    queue.append(sock)
    return sock


class FakeBridge:
    """Records calls, returns a canned dict (or raises)."""

    def __init__(
        self,
        result: dict[str, Any] | None = None,
        error: Exception | None = None,
    ) -> None:
        self.calls: list[tuple[str, dict[str, Any] | None]] = []
        self.lua_calls: list[str] = []
        self.result = result if result is not None else {"ok": True, "value": 1}
        self.error = error

    def call(
        self, operation: str, params: dict[str, Any] | None = None
    ) -> dict[str, Any]:
        self.calls.append((operation, params))
        if self.error is not None:
            raise self.error
        return self.result

    def lua(self, code: str) -> str:
        self.lua_calls.append(code)
        return "lua-result"


def run_tool(bridge: FakeBridge, name: str, **kwargs: Any) -> str:  # noqa: ANN401
    """Call one registered tool through the public ``MCPServer.call_tool``."""
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    result = asyncio.run(server.call_tool(name, kwargs))
    assert isinstance(result, CallToolResult), result
    assert not result.is_error
    first = result.content[0]
    assert isinstance(first, TextContent), first
    return first.text
