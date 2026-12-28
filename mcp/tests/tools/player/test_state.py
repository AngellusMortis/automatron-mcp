"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

import asyncio

# run_tool takes the tool name as its own `name` param, so a tool argument
# called `name` must be forwarded positionally through the public call.
from automatron_mcp.server import configure, server
from automatron_mcp.types import RenameAgentResult
from tests.conftest import FakeBridge, run_tool


def test_get_agent_status_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_agent_status")
    assert bridge.calls == [("agent_status", None)]


def test_respawn_agent_forwards_empty_params() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "respawn_agent")
    assert bridge.calls == [("respawn_agent", {})]


def test_rename_agent_forwards() -> None:
    bridge = FakeBridge()
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    result = asyncio.run(server.call_tool("rename_agent", {"name": "Bender"}))
    assert not result.is_error
    assert result.structured_content == {"name": ""}
    assert isinstance(
        RenameAgentResult.model_validate(result.structured_content), RenameAgentResult
    )
    assert bridge.calls == [("rename_agent", {"name": "Bender"})]


def test_set_agent_color_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "set_agent_color", r=38, g=76, b=115)
    assert bridge.calls == [("set_agent_color", {"r": 38, "g": 76, "b": 115})]
