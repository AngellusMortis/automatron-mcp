"""Tests for the vision tool: forwarding and row round-trip."""

from __future__ import annotations

from automatron_mcp.types import Position, VisionResult
from tests.conftest import FakeBridge, run_tool


def test_vision_defaults_forward_all_params() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "vision")
    assert bridge.calls == [
        (
            "vision",
            {"x": 0, "y": 0, "size": None, "surface": None, "force": None},
        )
    ]


def test_vision_forwards_params() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "vision", x=12, y=-4, size=24, surface="nauvis", force="player")
    assert bridge.calls == [
        (
            "vision",
            {"x": 12, "y": -4, "size": 24, "surface": "nauvis", "force": "player"},
        )
    ]


def test_vision_rows_round_trip() -> None:
    size = 2
    result = VisionResult.model_validate(
        {
            "size": size,
            "center": {"x": 0, "y": 0},
            "rows": ["?.", ".."],
        }
    )
    assert result.size == size
    assert result.center == Position(x=0, y=0)
    assert result.rows == ["?.", ".."]


def test_vision_empty_rows() -> None:
    result = VisionResult.model_validate({"size": 0})
    assert result.rows == []
    assert result.center is None
