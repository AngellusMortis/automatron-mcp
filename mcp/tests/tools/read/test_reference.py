"""Tests for the game_reference tool: forwards operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_game_reference_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "game_reference", kind="entity", query="tree")
    assert bridge.calls == [
        (
            "game_reference",
            {"kind": "entity", "query": "tree", "offset": 0, "limit": 100},
        )
    ]


def test_game_reference_defaults() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "game_reference")
    assert bridge.calls == [
        (
            "game_reference",
            {"kind": None, "query": None, "offset": 0, "limit": 100},
        )
    ]
