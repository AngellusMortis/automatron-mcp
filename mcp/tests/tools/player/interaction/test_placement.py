"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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
