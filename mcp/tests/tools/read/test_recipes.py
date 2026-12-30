"""Tests for the recipe lookup tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_find_recipes_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "find_recipes", query="gear")
    assert bridge.calls == [
        (
            "find_recipes",
            {
                "query": "gear",
                "category": None,
                "force": None,
                "include_locked": False,
                "offset": 0,
                "limit": 50,
            },
        )
    ]


def test_recipe_machines_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "recipe_machines", recipe="iron-plate")
    assert bridge.calls == [
        ("recipe_machines", {"recipe": "iron-plate", "force": None})
    ]


def test_recipe_details_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "recipe_details", recipe="iron-plate")
    assert bridge.calls == [("recipe_details", {"recipe": "iron-plate", "force": None})]
