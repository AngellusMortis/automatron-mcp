"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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


def test_production_stats_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "production_stats", item="iron-plate")
    assert bridge.calls == [
        (
            "production_stats",
            {"item": "iron-plate", "force": None, "surface": None, "window": None},
        )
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
                "initiative": False,
            },
        )
    ]


def test_attention_initiative_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "attention", initiative=True)
    assert bridge.calls == [
        (
            "attention",
            {
                "surface": None,
                "force": None,
                "position": None,
                "radius": None,
                "limit": 20,
                "scan_cap": 2500,
                "initiative": True,
            },
        )
    ]


def test_production_sample_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "production_sample", item="iron-plate")
    assert bridge.calls == [
        (
            "production_sample",
            {"item": "iron-plate", "force": None, "surface": None, "window": None},
        )
    ]


def test_belt_route_forwards() -> None:
    bridge = FakeBridge()
    run_tool(
        bridge,
        "belt_route",
        from_position={"x": 0, "y": 0},
        to_position={"x": 4, "y": 0},
    )
    assert bridge.calls == [
        (
            "belt_route",
            {
                "from_position": {"x": 0, "y": 0},
                "to_position": {"x": 4, "y": 0},
                "surface": None,
            },
        )
    ]


def test_plan_production_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "plan_production", item="iron-plate")
    assert bridge.calls == [
        ("plan_production", {"item": "iron-plate", "rate": 10, "force": None})
    ]
