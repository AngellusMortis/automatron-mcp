"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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
