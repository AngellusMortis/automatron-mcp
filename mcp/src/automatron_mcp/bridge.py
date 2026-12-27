"""Asyncio-native Source RCON transport and the mod's request protocol."""

from __future__ import annotations

import asyncio
import json
import struct
from typing import Any
from uuid import uuid4

MAX_PORT = 65536
MIN_PACKET_SIZE = 10
MAX_PACKET_SIZE = 64 * 1024 * 1024
AUTH_OK_KIND = 2
RESPONSE_ID = 2
TIMEOUT = 15


class BridgeError(RuntimeError):
    """A transport error or a rejected game operation."""


class Bridge:
    """Asyncio-native Source RCON transport and the mod's request protocol."""

    def __init__(
        self, password: str, host: str = "127.0.0.1", port: int = 27075
    ) -> None:
        if not password or not 0 < port < MAX_PORT:
            msg = "A valid RCON password and port are required"
            raise ValueError(msg)
        self.host, self.port, self._password = host, port, password
        self._lock = asyncio.Lock()

    @staticmethod
    async def _read(reader: asyncio.StreamReader, size: int) -> bytes:
        data = bytearray()
        while len(data) < size:
            part = await reader.read(size - len(data))
            if not part:
                msg = "RCON closed the connection"
                raise ConnectionError(msg)
            data.extend(part)
        return bytes(data)

    @classmethod
    async def _packet(cls, reader: asyncio.StreamReader) -> tuple[int, int, str]:
        size = struct.unpack("<i", await cls._read(reader, 4))[0]
        if not MIN_PACKET_SIZE <= size <= MAX_PACKET_SIZE:
            msg = "Invalid RCON packet size"
            raise BridgeError(msg)
        data = await cls._read(reader, size)
        ident, kind = struct.unpack("<ii", data[:8])
        return ident, kind, data[8:-2].decode("utf-8")

    @staticmethod
    async def _send(
        writer: asyncio.StreamWriter, ident: int, kind: int, text: str
    ) -> None:
        data = struct.pack("<ii", ident, kind) + text.encode("utf-8") + b"\0\0"
        writer.write(struct.pack("<i", len(data)) + data)
        await writer.drain()

    async def command(self, command: str) -> str:
        """
        Send one RCON command.

        Parameters
        ----------
        command : str
            The command to send over RCON.

        Returns
        -------
        str
            The response text.

        Raises
        ------
        BridgeError
            On authentication failure or an invalid packet.

        """
        async with self._lock:
            reader, writer = await asyncio.wait_for(
                asyncio.open_connection(self.host, self.port), timeout=TIMEOUT
            )
            try:
                await self._send(writer, 1, 3, self._password)
                while True:
                    ident, kind, _ = await self._packet(reader)
                    if ident == -1:
                        msg = "RCON authentication failed"
                        raise BridgeError(msg)
                    if ident == 1 and kind == AUTH_OK_KIND:
                        break
                await self._send(writer, 2, 2, command)
                while True:
                    ident, _, text = await self._packet(reader)
                    if ident == RESPONSE_ID:
                        return text
            finally:
                writer.close()
                await writer.wait_closed()

    async def call(
        self,
        operation: str,
        params: dict[str, Any] | None = None,
        *,
        request_id: str | None = None,
    ) -> dict[str, Any]:
        """
        Call one mod operation over the request protocol.

        Parameters
        ----------
        operation : str
            The mod operation to invoke.
        params : dict[str, Any] | None, optional
            Parameters forwarded to the mod.
        request_id : str | None, optional
            Request ID to reuse. A retry must use the same ID: the mod
            caches completed requests.

        Returns
        -------
        dict[str, Any]
            The mod's JSON response.

        Raises
        ------
        AssertionError
            If the retry loop finishes without returning.
        BridgeError
            On a rejected game operation or an unavailable RCON.

        """
        request_id = request_id or str(uuid4())
        request = {"id": request_id, "operation": operation, "params": params or {}}
        command = "/automatron-mcp " + json.dumps(
            request, ensure_ascii=True, separators=(",", ":")
        )
        # A retry must use the same ID: the mod caches completed requests.
        for attempt in range(2):
            try:
                raw = await self.command(command)
                for line in raw.splitlines():
                    try:
                        response = json.loads(line)
                    except ValueError:
                        continue
                    if isinstance(response, dict) and response.get("id") == request_id:
                        if not response.get("ok"):
                            msg = response.get("error", "Game operation failed")
                            raise BridgeError(msg)
                        return response
                msg = "No matching mod response; is Automatron MCP enabled?"
                raise BridgeError(msg)
            except (OSError, TimeoutError) as exc:
                if attempt:
                    msg = (
                        f"RCON unavailable; retain "
                        f"request_id={request_id} when retrying"
                    )
                    raise BridgeError(msg) from exc
        # the last attempt always raises or returns, so this is unreachable
        msg = "unreachable"  # pragma: no cover
        raise AssertionError(msg)  # pragma: no cover

    async def lua(self, code: str) -> str:
        """
        Explicit administrative escape hatch.

        Outside the constrained agent operations.

        Parameters
        ----------
        code : str
            The Lua to run as a silent command.

        Returns
        -------
        str
            The command's response text.

        """
        return await self.command("/silent-command " + code)
