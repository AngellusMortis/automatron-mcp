"""Serialized Source RCON transport and the mod's request protocol."""

from __future__ import annotations

import json
import socket
import struct
import threading
from typing import Any
from uuid import uuid4

MAX_PORT = 65536
MIN_PACKET_SIZE = 10
MAX_PACKET_SIZE = 64 * 1024 * 1024
AUTH_OK_KIND = 2
RESPONSE_ID = 2


class BridgeError(RuntimeError):
    """A transport error or a rejected game operation."""


class Bridge:
    """Serialized Source RCON transport and the mod's request protocol."""

    def __init__(
        self, password: str, host: str = "127.0.0.1", port: int = 27075
    ) -> None:
        if host not in {"127.0.0.1", "localhost", "::1"}:
            msg = "Use a loopback RCON address"
            raise ValueError(msg)
        if not password or not 0 < port < MAX_PORT:
            msg = "A valid RCON password and port are required"
            raise ValueError(msg)
        self.host, self.port, self._password = host, port, password
        self._lock = threading.RLock()

    @staticmethod
    def _read(sock: socket.socket, size: int) -> bytes:
        data = bytearray()
        while len(data) < size:
            part = sock.recv(size - len(data))
            if not part:
                msg = "RCON closed the connection"
                raise ConnectionError(msg)
            data.extend(part)
        return bytes(data)

    @classmethod
    def _packet(cls, sock: socket.socket) -> tuple[int, int, str]:
        size = struct.unpack("<i", cls._read(sock, 4))[0]
        if not MIN_PACKET_SIZE <= size <= MAX_PACKET_SIZE:
            msg = "Invalid RCON packet size"
            raise BridgeError(msg)
        data = cls._read(sock, size)
        ident, kind = struct.unpack("<ii", data[:8])
        return ident, kind, data[8:-2].decode("utf-8")

    @staticmethod
    def _send(sock: socket.socket, ident: int, kind: int, text: str) -> None:
        data = struct.pack("<ii", ident, kind) + text.encode("utf-8") + b"\0\0"
        sock.sendall(struct.pack("<i", len(data)) + data)

    def command(self, command: str) -> str:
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
        with (
            self._lock,
            socket.create_connection((self.host, self.port), timeout=15) as sock,
        ):
            self._send(sock, 1, 3, self._password)
            while True:
                ident, kind, _ = self._packet(sock)
                if ident == -1:
                    msg = "RCON authentication failed"
                    raise BridgeError(msg)
                if ident == 1 and kind == AUTH_OK_KIND:
                    break
            self._send(sock, 2, 2, command)
            while True:
                ident, _, text = self._packet(sock)
                if ident == RESPONSE_ID:
                    return text

    def call(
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
        with self._lock:
            for attempt in range(2):
                try:
                    raw = self.command(command)
                    for line in raw.splitlines():
                        try:
                            response = json.loads(line)
                        except ValueError:
                            continue
                        if (
                            isinstance(response, dict)
                            and response.get("id") == request_id
                        ):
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
        msg = "unreachable"
        raise AssertionError(msg)

    def lua(self, code: str) -> str:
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
        return self.command("/silent-command " + code)
