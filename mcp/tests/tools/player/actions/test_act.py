"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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


def test_shoot_at_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "shoot_at", position={"x": 1, "y": 1})
    assert bridge.calls == [("shoot_at", {"position": {"x": 1, "y": 1}, "seconds": 2})]
