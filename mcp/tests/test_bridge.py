"""Tests for Bridge: asyncio Source RCON transport and the mod request protocol."""

from __future__ import annotations

import asyncio
import json
from typing import override
from uuid import UUID

import pytest

from automatron_mcp.bridge import (
    MAX_PACKET_SIZE,
    MIN_PACKET_SIZE,
    Bridge,
    BridgeError,
)
from tests.conftest import FakeConnection, fake, packet, sized_packet


def test_init_rejects_empty_password() -> None:
    with pytest.raises(ValueError, match="password and port"):
        Bridge("")


@pytest.mark.parametrize("port", [0, 65536, -1])
def test_init_rejects_bad_port(port: int) -> None:
    with pytest.raises(ValueError, match="password and port"):
        Bridge("secret", port=port)


def test_command_auth_and_response(queue: list[FakeConnection]) -> None:
    sock = fake(queue, packet(1, 2, ""), packet(2, 0, "hello"))
    assert asyncio.run(Bridge("secret").command("ping")) == "hello"
    assert sock.sent[0] == packet(1, 3, "secret")
    assert sock.sent[1] == packet(2, 2, "ping")


def test_concurrent_commands_get_distinct_ids_and_interleaved_responses(
    queue: list[FakeConnection],
) -> None:
    sock = fake(
        queue,
        packet(1, 2, ""),
        packet(3, 0, "second"),
        packet(2, 0, "first"),
    )
    bridge = Bridge("secret")

    async def main() -> None:
        first, second = await asyncio.gather(
            bridge.command("one"), bridge.command("two")
        )
        assert first == "first"
        assert second == "second"

    asyncio.run(main())
    assert sock.sent[1:] == [packet(2, 2, "one"), packet(3, 2, "two")]


def test_dropped_connection_fails_all_pending(queue: list[FakeConnection]) -> None:
    fake(queue, packet(1, 2, ""))
    bridge = Bridge("secret")

    async def main() -> None:
        results = await asyncio.gather(
            bridge.command("one"), bridge.command("two"), return_exceptions=True
        )
        assert all(isinstance(r, ConnectionError) for r in results)

    asyncio.run(main())


def test_command_skips_stray_packets_before_auth_ok(
    queue: list[FakeConnection],
) -> None:
    fake(queue, packet(2, 0, "stray"), packet(1, 2, ""), packet(2, 0, "ok"))
    assert asyncio.run(Bridge("secret").command("ping")) == "ok"


def test_command_auth_failure(queue: list[FakeConnection]) -> None:
    sock = fake(queue, packet(-1, 2, ""))
    with pytest.raises(BridgeError, match="authentication failed"):
        asyncio.run(Bridge("secret").command("ping"))
    assert sock.closed  # _close closes the writer on auth failure


def test_command_bad_packet_size(queue: list[FakeConnection]) -> None:
    fake(queue, sized_packet(MIN_PACKET_SIZE - 1))
    with pytest.raises(BridgeError, match="packet size"):
        asyncio.run(Bridge("secret").command("ping"))


def test_command_too_large_packet_size(queue: list[FakeConnection]) -> None:
    fake(queue, sized_packet(MAX_PACKET_SIZE + 1))
    with pytest.raises(BridgeError, match="packet size"):
        asyncio.run(Bridge("secret").command("ping"))


def test_command_closed_connection(queue: list[FakeConnection]) -> None:
    fake(queue)
    with pytest.raises(ConnectionError, match="closed"):
        asyncio.run(Bridge("secret").command("ping"))


def test_command_reads_across_small_chunks(queue: list[FakeConnection]) -> None:
    fake(queue, packet(1, 2, ""), packet(2, 0, "hello"), chunk_size=3)
    assert asyncio.run(Bridge("secret").command("ping")) == "hello"


def test_call_sends_request_and_returns_response(queue: list[FakeConnection]) -> None:
    response = {"id": "req-1", "ok": True, "value": 42}
    sock = fake(queue, packet(1, 2, ""), packet(2, 0, json.dumps(response)))
    assert asyncio.run(Bridge("secret").call("ping", request_id="req-1")) == response
    assert sock.sent[1] == packet(
        2,
        2,
        '/mcp {"id":"req-1","operation":"ping","params":{}}',
    )


def test_call_keeps_unicode_ascii(queue: list[FakeConnection]) -> None:
    response = {"id": "req-1", "ok": True}
    sock = fake(queue, packet(1, 2, ""), packet(2, 0, json.dumps(response)))
    asyncio.run(
        Bridge("secret").call("observe", {"name": "caf\u00e9"}, request_id="req-1")
    )
    assert b"caf\\u00e9" in sock.sent[1]


def test_call_skips_non_json_and_other_ids(queue: list[FakeConnection]) -> None:
    fake(
        queue,
        packet(1, 2, ""),
        packet(2, 0, 'noise\n{"id":"other","ok":true}\n{"id":"req-1","ok":true}'),
    )
    assert asyncio.run(Bridge("secret").call("ping", request_id="req-1")) == {
        "id": "req-1",
        "ok": True,
    }


def test_call_ok_false_raises(queue: list[FakeConnection]) -> None:
    fake(
        queue,
        packet(1, 2, ""),
        packet(2, 0, json.dumps({"id": "req-1", "ok": False, "error": "boom"})),
    )
    with pytest.raises(BridgeError, match="boom"):
        asyncio.run(Bridge("secret").call("ping", request_id="req-1"))


def test_call_ok_false_without_error(queue: list[FakeConnection]) -> None:
    fake(
        queue,
        packet(1, 2, ""),
        packet(2, 0, json.dumps({"id": "req-1", "ok": False})),
    )
    with pytest.raises(BridgeError, match="Game operation failed"):
        asyncio.run(Bridge("secret").call("ping", request_id="req-1"))


def test_call_missing_response(queue: list[FakeConnection]) -> None:
    fake(queue, packet(1, 2, ""), packet(2, 0, "no json here"))
    with pytest.raises(BridgeError, match="No matching mod response"):
        asyncio.run(Bridge("secret").call("ping", request_id="req-1"))


def test_call_retries_with_same_request_id(queue: list[FakeConnection]) -> None:
    # First attempt: auth OK, then the connection drops mid-response.
    # Second attempt: same request_id, response OK (packet id 3: ids
    # increment per command, so the retry is not id 2 again).
    first = fake(queue, packet(1, 2, ""))
    second = fake(
        queue,
        packet(1, 2, ""),
        packet(3, 0, json.dumps({"id": "req-1", "ok": True})),
    )
    assert asyncio.run(Bridge("secret").call("ping", request_id="req-1")) == {
        "id": "req-1",
        "ok": True,
    }
    # Both attempts sent the identical command text, reusing the request_id.
    assert first.sent[1][8:-2] == second.sent[1][8:-2]


def test_call_generates_request_id(
    queue: list[FakeConnection], monkeypatch: pytest.MonkeyPatch
) -> None:
    generated = UUID("12345678-1234-5678-1234-567812345678")
    monkeypatch.setattr("automatron_mcp.bridge.uuid4", lambda: generated)
    sock = fake(
        queue,
        packet(1, 2, ""),
        packet(2, 0, json.dumps({"id": str(generated), "ok": True})),
    )
    assert asyncio.run(Bridge("secret").call("ping")) == {
        "id": str(generated),
        "ok": True,
    }
    assert b'"id":"12345678-1234-5678-1234-567812345678"' in sock.sent[1]


def test_call_unavailable_after_two_attempts(queue: list[FakeConnection]) -> None:
    fake(queue, packet(1, 2, ""))
    fake(queue, packet(1, 2, ""))
    with pytest.raises(BridgeError, match="RCON unavailable"):
        asyncio.run(Bridge("secret").call("ping", request_id="req-1"))


def test_close_closes_the_writer(queue: list[FakeConnection]) -> None:
    # _close must close the writer, not just drop the reference: an
    # unclosed StreamWriter surfaces as a ResourceWarning error under
    # PYTHONDEVMODE, which failed the e2e scope tests.
    sock = fake(queue, packet(1, 2, ""), packet(2, 0, "one"))
    bridge = Bridge("secret")

    async def main() -> None:
        assert await bridge.command("ping") == "one"
        await bridge._close()  # noqa: SLF001

    asyncio.run(main())
    assert sock.closed
    assert bridge._writer is None  # noqa: SLF001


def test_command_reuses_connection(queue: list[FakeConnection]) -> None:
    # one connect, one auth, for two commands on the same Bridge; the
    # reader keeps the socket open until the scripted bytes run out.
    sock = fake(queue, packet(1, 2, ""), packet(2, 0, "one"), packet(3, 0, "two"))
    bridge = Bridge("secret")

    async def main() -> None:
        assert await bridge.command("ping") == "one"
        assert await bridge.command("ping") == "two"

    asyncio.run(main())
    assert sock.sent == [
        packet(1, 3, "secret"),
        packet(2, 2, "ping"),
        packet(3, 2, "ping"),
    ]


def test_command_reconnects_after_drop(queue: list[FakeConnection]) -> None:
    first = fake(queue, packet(1, 2, ""))  # drops during the response read
    second = fake(queue, packet(1, 2, ""), packet(3, 0, "ok"))
    bridge = Bridge("secret")
    with pytest.raises(ConnectionError):
        asyncio.run(bridge.command("ping"))
    assert asyncio.run(bridge.command("ping")) == "ok"
    assert first.closed
    assert second.sent[0] == packet(1, 3, "secret")
    assert not second.closed


def test_command_times_out_when_game_stops_answering(
    queue: list[FakeConnection], monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr("automatron_mcp.bridge.TIMEOUT", 0.1)

    class SlowConnection(FakeConnection):
        @override
        async def read(self, size: int) -> bytes:
            await asyncio.sleep(10)
            return b""

    queue.append(SlowConnection([]))
    queue.append(fake(queue, packet(1, 2, ""), packet(3, 0, "ok")))
    bridge = Bridge("secret")
    with pytest.raises(TimeoutError, match="RCON timed out"):
        asyncio.run(bridge.command("ping"))
    assert asyncio.run(bridge.command("ping")) == "ok"


def test_lua_wraps_command(queue: list[FakeConnection]) -> None:
    sock = fake(queue, packet(1, 2, ""), packet(2, 0, "42"))
    assert asyncio.run(Bridge("secret").lua("return 42")) == "42"
    assert sock.sent[1] == packet(2, 2, "/silent-command return 42")
