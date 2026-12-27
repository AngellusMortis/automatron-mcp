"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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
