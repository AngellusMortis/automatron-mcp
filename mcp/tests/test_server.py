"""Tests for the server tools: forward operation/params, wrap BridgeError."""

from __future__ import annotations

import asyncio
import json

import pytest
from mcp.server.mcpserver.exceptions import ToolError

from automatron_mcp.bridge import BridgeError
from automatron_mcp.server import configure, server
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


def test_deconstruct_entity_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "deconstruct_entity", unit_number=42)
    assert bridge.calls == [
        (
            "deconstruct_entity",
            {
                "unit_number": 42,
                "name": None,
                "position": None,
                "surface": None,
                "count": 1,
                "timeout_seconds": 120,
                "timeout": 120,
            },
        )
    ]


def test_production_stats_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "production_stats", item="iron-plate")
    assert bridge.calls == [
        ("production_stats", {"item": "iron-plate", "force": None, "surface": None})
    ]


def test_attention_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "attention", radius=32)
    assert bridge.calls == [
        (
            "attention",
            {
                "surface": None,
                "force": None,
                "position": None,
                "radius": 32,
                "limit": 20,
                "scan_cap": 2500,
            },
        )
    ]


def test_plan_production_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "plan_production", item="iron-plate")
    assert bridge.calls == [
        ("plan_production", {"item": "iron-plate", "rate": 10, "force": None})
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
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    with pytest.raises(ToolError, match="boom"):
        asyncio.run(server.call_tool("automatron_ping", {}))


def test_os_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=OSError("down"))
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    with pytest.raises(ToolError, match="down"):
        asyncio.run(server.call_tool("get_world", {}))


def test_inspect_entity_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_entity", unit_number=42)
    assert bridge.calls == [
        (
            "inspect_entity",
            {"unit_number": 42, "name": None, "position": None, "surface": "nauvis"},
        )
    ]


def test_mine_entity_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "mine_entity", unit_number=7, timeout_seconds=30)
    assert bridge.calls == [
        (
            "mine_entity",
            {
                "unit_number": 7,
                "name": None,
                "position": None,
                "surface": None,
                "count": 1,
                "timeout_seconds": 30,
                "timeout": 30,
            },
        )
    ]


def test_configure_entity_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "configure_entity", unit_number=9, rotate=True)
    assert bridge.calls == [
        (
            "configure_entity",
            {
                "unit_number": 9,
                "name": None,
                "position": None,
                "surface": None,
                "recipe": None,
                "rotate": True,
                "direction": None,
                "station_name": None,
                "control_parameters": None,
            },
        )
    ]


def test_research_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "research")
    assert bridge.calls == [("research", {"start": None, "force": "player"})]


def test_trains_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "trains")
    assert bridge.calls == [
        (
            "trains",
            {
                "train_id": None,
                "surface": None,
                "manual_mode": None,
                "schedule": None,
                "go_to_station": None,
            },
        )
    ]


def test_blueprint_catalog_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "blueprint_catalog", query="rail")
    assert bridge.calls == [
        (
            "blueprint_catalog",
            {
                "ref": None,
                "query": "rail",
                "recursive": False,
                "offset": 0,
                "limit": 100,
            },
        )
    ]


def test_capture_blueprint_forwards() -> None:
    bridge = FakeBridge()
    area = {"left_top": {"x": 0, "y": 0}, "right_bottom": {"x": 2, "y": 2}}
    run_tool(bridge, "capture_blueprint", surface="nauvis", area=area)
    assert bridge.calls == [
        (
            "blueprint_capture",
            {
                "surface": "nauvis",
                "area": area,
                "label": "Captured layout",
                "include_tiles": False,
                "include_trains": False,
            },
        )
    ]


def test_import_blueprint_forwards_data() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "import_blueprint", data="0eA=")
    assert bridge.calls == [("blueprint_import", {"data": "0eA="})]


def test_export_blueprint_forwards_ref() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "export_blueprint", ref="bp-1")
    assert bridge.calls == [("blueprint_export", {"ref": "bp-1"})]


def test_inspect_blueprint_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_blueprint", ref="bp-1", include_entities=True)
    assert bridge.calls == [
        ("blueprint_inspect", {"ref": "bp-1", "include_entities": True})
    ]


def test_find_sites_forwards() -> None:
    bridge = FakeBridge()
    area = {"left_top": {"x": 0, "y": 0}, "right_bottom": {"x": 4, "y": 4}}
    run_tool(bridge, "find_sites", ref="bp-1", surface="nauvis", area=area)
    assert bridge.calls == [
        (
            "find_sites",
            {
                "ref": "bp-1",
                "surface": "nauvis",
                "area": area,
                "direction": 0,
                "step": 32,
                "allow_resources": False,
                "offset": 0,
                "limit": 200,
            },
        )
    ]


def test_create_plan_forwards() -> None:
    bridge = FakeBridge()
    components = [{"ref": "bp-1", "position": {"x": 1, "y": 2}}]
    run_tool(bridge, "create_plan", surface="nauvis", components=components)
    assert bridge.calls == [
        (
            "plan_create",
            {
                "surface": "nauvis",
                "components": components,
                "label": "Construction plan",
            },
        )
    ]


def test_inspect_plan_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_plan", plan_id="plan-1")
    assert bridge.calls == [("plan_inspect", {"plan_id": "plan-1"})]


def test_preview_plan_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "preview_plan", plan_id="plan-1")
    assert bridge.calls == [("plan_preview", {"plan_id": "plan-1", "seconds": 60})]


def test_apply_plan_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "apply_plan", plan_id="plan-1", mode="ghosts")
    assert bridge.calls == [("plan_apply", {"plan_id": "plan-1", "mode": "ghosts"})]


def test_shoot_at_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "shoot_at", position={"x": 1, "y": 1})
    assert bridge.calls == [("shoot_at", {"position": {"x": 1, "y": 1}, "seconds": 2})]


def test_inspect_flow_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_flow", unit_number=3)
    assert bridge.calls == [
        (
            "inspect_flow",
            {"unit_number": 3, "name": None, "position": None, "surface": "nauvis"},
        )
    ]


def test_preflight_action_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "preflight_action", kind="place", item="stone-furnace")
    assert bridge.calls == [
        (
            "preflight_action",
            {
                "kind": "place",
                "item": "stone-furnace",
                "position": None,
                "direction": 0,
                "underground_type": None,
                "quality": "normal",
                "count": 1,
                "inventory": None,
                "unit_number": None,
                "name": None,
                "surface": None,
                "stand_position": None,
            },
        )
    ]


def test_request_camera_shot_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "request_camera_shot", preset="detail")
    assert bridge.calls == [
        (
            "camera_shot",
            {"preset": "detail", "resolution": None, "show_entity_info": None},
        )
    ]


def test_tool_result_is_json_of_canned_dict() -> None:
    bridge = FakeBridge(result={"ok": True, "caf\u00e9": "x"})
    assert run_tool(bridge, "automatron_ping") == '{"ok": true, "caf\u00e9": "x"}'
