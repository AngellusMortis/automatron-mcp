"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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
