"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

import asyncio

# run_tool takes the tool name as its own `name` param, so a tool argument
# called `name` must be forwarded positionally through the public call.
from automatron_mcp.server import configure, server
from automatron_mcp.types import RenamePlayerResult
from tests.conftest import FakeBridge, run_tool


def test_get_player_status_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_player_status")
    assert bridge.calls == [("player_status", None)]


def test_respawn_player_forwards_empty_params() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "respawn_player")
    assert bridge.calls == [("respawn_player", {})]


def test_rename_player_forwards() -> None:
    bridge = FakeBridge()
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    result = asyncio.run(server.call_tool("rename_player", {"name": "Bender"}))
    assert not result.is_error
    assert result.structured_content == {"name": ""}
    assert isinstance(
        RenamePlayerResult.model_validate(result.structured_content), RenamePlayerResult
    )
    assert bridge.calls == [("rename_player", {"name": "Bender"})]


def test_set_player_color_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "set_player_color", r=38, g=76, b=115)
    assert bridge.calls == [("set_player_color", {"r": 38, "g": 76, "b": 115})]
