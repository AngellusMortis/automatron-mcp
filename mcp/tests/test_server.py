"""Tests for server.py tools: forward operation/params, wrap BridgeError."""

from __future__ import annotations

import asyncio
import json

import pytest
from mcp.server.mcpserver.exceptions import ToolError

from automatron_mcp.bridge import BridgeError
from automatron_mcp.server import create_server
from tests.conftest import FakeBridge, run_tool


def test_automatron_ping_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "automatron_ping") == json.dumps(
        bridge.result, ensure_ascii=False
    )
    assert bridge.calls == [("ping", None)]


def test_get_world_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_world")
    assert bridge.calls == [("world", None)]


def test_get_agent_status_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_agent_status")
    assert bridge.calls == [("agent_status", None)]


def test_move_to_defaults() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "move_to", x=1.5, y=-2.0)
    assert bridge.calls == [
        (
            "move_to",
            {
                "x": 1.5,
                "y": -2.0,
                "surface": None,
                "within": 0.5,
                "timeout_seconds": 120,
                "timeout": 120,
            },
        )
    ]


def test_move_to_explicit() -> None:
    bridge = FakeBridge()
    run_tool(
        bridge, "move_to", x=3, y=4, surface="nauvis", within=1.5, timeout_seconds=30
    )
    assert bridge.calls == [
        (
            "move_to",
            {
                "x": 3,
                "y": 4,
                "surface": "nauvis",
                "within": 1.5,
                "timeout_seconds": 30,
                "timeout": 30,
            },
        )
    ]


def test_craft_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "craft", recipe="iron-gear-wheel", count=2)
    assert bridge.calls == [
        ("craft", {"recipe": "iron-gear-wheel", "count": 2, "quality": None})
    ]


def test_observe_defaults() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "observe")
    assert bridge.calls == [
        (
            "observe",
            {
                "surface": "nauvis",
                "area": None,
                "position": None,
                "radius": 32,
                "names": None,
                "types": None,
                "detailed": False,
                "offset": 0,
                "limit": 100,
            },
        )
    ]


def test_get_action_status_forwards_action_id() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "get_action_status", action_id="a-1")
    assert bridge.calls == [("action_status", {"action_id": "a-1"})]


def test_cancel_action_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "cancel_action")
    assert bridge.calls == [("cancel_action", None)]


def test_place_entity_forwards() -> None:
    bridge = FakeBridge()
    run_tool(
        bridge,
        "place_entity",
        item="assembling-machine-1",
        position={"x": 1, "y": 1},
    )
    assert bridge.calls == [
        (
            "place_entity",
            {
                "item": "assembling-machine-1",
                "position": {"x": 1, "y": 1},
                "direction": 0,
                "quality": "normal",
                "underground_type": None,
            },
        )
    ]


def test_transfer_items_forwards() -> None:
    bridge = FakeBridge()
    run_tool(
        bridge,
        "transfer_items",
        item="iron-plate",
        count=5,
        direction="to_entity",
        unit_number=42,
    )
    assert bridge.calls == [
        (
            "transfer_items",
            {
                "item": "iron-plate",
                "count": 5,
                "direction": "to_entity",
                "unit_number": 42,
                "name": None,
                "position": None,
                "surface": None,
                "inventory": None,
                "quality": "normal",
            },
        )
    ]


def test_list_prototypes_uses_prototypes_operation() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "list_prototypes", kind="item", query="iron")
    assert bridge.calls == [
        ("prototypes", {"kind": "item", "query": "iron", "offset": 0, "limit": 100})
    ]


def test_list_recipes_uses_recipes_operation() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "list_recipes", query="gear")
    assert bridge.calls == [
        (
            "recipes",
            {"query": "gear", "include_locked": False, "offset": 0, "limit": 50},
        )
    ]


def test_execute_lua_uses_bridge_lua() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "execute_lua", code="return 1") == "lua-result"
    assert bridge.lua_calls == ["return 1"]
    assert bridge.calls == []


def test_respawn_agent_forwards_empty_params() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "respawn_agent")
    assert bridge.calls == [("respawn_agent", {})]


def test_bridge_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=BridgeError("boom"))
    with pytest.raises(ToolError, match="boom"):
        asyncio.run(create_server(bridge).call_tool("automatron_ping", {}))  # type: ignore[arg-type]


def test_os_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=OSError("down"))
    with pytest.raises(ToolError, match="down"):
        asyncio.run(create_server(bridge).call_tool("get_world", {}))  # type: ignore[arg-type]


def test_tool_result_is_json_of_canned_dict() -> None:
    bridge = FakeBridge(result={"ok": True, "caf\u00e9": "x"})
    assert run_tool(bridge, "automatron_ping") == '{"ok": true, "caf\u00e9": "x"}'
