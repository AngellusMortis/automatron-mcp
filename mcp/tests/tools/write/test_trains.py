"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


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
