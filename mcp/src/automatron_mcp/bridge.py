"""Asyncio-native Source RCON transport and the mod's request protocol."""

from __future__ import annotations

import asyncio
import json
import logging
import struct
from typing import Any
from uuid import uuid4

log = logging.getLogger(__name__)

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
        self._reader: asyncio.StreamReader | None = None
        self._writer: asyncio.StreamWriter | None = None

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
        TimeoutError
            If no response arrives within ``TIMEOUT`` seconds.

        """
        async with self._lock:
            try:
                return await asyncio.wait_for(self._exchange(command), timeout=TIMEOUT)
            except TimeoutError:
                # a hung game must not hold the lock forever: drop the
                # socket so the next call reconnects, then report it
                await self._close()
                log.warning("rcon %s:%s timed out", self.host, self.port)
                msg = "RCON timed out"
                raise TimeoutError(msg) from None

    async def _exchange(self, command: str) -> str:
        """Send one command and wait for its response, without a deadline."""
        if self._reader is None or self._writer is None:
            try:
                log.info("rcon connect %s:%s", self.host, self.port)
                self._reader, self._writer = await asyncio.open_connection(
                    self.host, self.port
                )
                await self._authenticate()
            except (BridgeError, ConnectionError, OSError) as exc:
                # a half-open socket would skip reconnecting next time
                await self._close()
                log.warning("rcon connect %s:%s failed: %s", self.host, self.port, exc)
                raise
        try:
            log.debug("rcon request %r", command)
            await self._send(self._writer, 2, 2, command)
            while True:
                ident, _, text = await self._packet(self._reader)
                log.debug("rcon response id=%s text=%r", ident, text)
                if ident == RESPONSE_ID:
                    return text
        except (ConnectionError, OSError) as exc:
            await self._close()
            log.warning("rcon connection %s:%s dropped: %s", self.host, self.port, exc)
            msg = "RCON connection dropped"
            raise ConnectionError(msg) from exc

    async def _authenticate(self) -> None:
        if self._reader is None or self._writer is None:
            msg = "RCON connection not open"
            raise BridgeError(msg)
        await self._send(self._writer, 1, 3, self._password)
        while True:
            ident, kind, _ = await self._packet(self._reader)
            log.debug("rcon auth packet id=%s kind=%s", ident, kind)
            if ident == -1:
                msg = "RCON authentication failed"
                raise BridgeError(msg)
            if ident == 1 and kind == AUTH_OK_KIND:
                return

    async def _close(self) -> None:
        if self._writer is not None:
            self._writer.close()
            await self._writer.wait_closed()
        self._reader = None
        self._writer = None

    async def call(
        self,
        operation: str,
        # dict[str, Any]: typing is handled by tools invoking the bridge.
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
        command = "/mcp " + json.dumps(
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
                    log.warning("rcon attempt %s failed: %s", attempt, exc)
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
