"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_request_camera_shot_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "request_camera_shot", preset="detail")
    assert bridge.calls == [
        (
            "camera_shot",
            {"preset": "detail", "resolution": None, "show_entity_info": None},
        )
    ]
