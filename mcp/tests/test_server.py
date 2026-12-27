"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

import asyncio

import pytest
from mcp.server.mcpserver.exceptions import ToolError

from automatron_mcp.bridge import BridgeError
from automatron_mcp.server import configure, server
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


def test_tool_result_is_json_of_canned_dict() -> None:
    bridge = FakeBridge(result={"ok": True, "caf\u00e9": "x"})
    assert run_tool(bridge, "automatron_ping") == '{"ok": true, "caf\u00e9": "x"}'
