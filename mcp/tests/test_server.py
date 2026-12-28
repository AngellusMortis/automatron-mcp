"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

import asyncio

import pytest
from fastmcp.exceptions import ToolError

from automatron_mcp.bridge import BridgeError
from automatron_mcp.server import configure, server
from automatron_mcp.types import PingResult
from tests.conftest import FakeBridge, run_tool


def test_bridge_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=BridgeError("boom"))
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    with pytest.raises(ToolError, match="boom"):
        asyncio.run(server.call_tool("automatron_ping", {}))


def test_os_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=OSError("down"))
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    with pytest.raises(ToolError, match="down"):
        asyncio.run(server.call_tool("get_world", {}))


def test_tool_result_is_model_of_canned_envelope() -> None:
    bridge = FakeBridge(
        result={
            "id": "req-1",
            "ok": True,
            "tick": 7,
            "result": {
                "version": "0.1.0",
                "factorio_version": "2.1.0",
                "connected_players": 1,
                "capabilities": ["ping"],
            },
            "error": None,
        }
    )
    result = run_tool(bridge, "automatron_ping")
    assert isinstance(result, PingResult)
    assert result.version == "0.1.0"
    assert result.factorio_version == "2.1.0"
    assert result.connected_players == 1
    assert result.capabilities == ["ping"]
