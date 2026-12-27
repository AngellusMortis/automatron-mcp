"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_capture_blueprint_forwards() -> None:
    bridge = FakeBridge()
    area = {"left_top": {"x": 0, "y": 0}, "right_bottom": {"x": 2, "y": 2}}
    run_tool(bridge, "capture_blueprint", surface="nauvis", area=area)
    assert bridge.calls == [
        (
            "blueprint_capture",
            {
                "surface": "nauvis",
                "area": area,
                "label": "Captured layout",
                "include_tiles": False,
                "include_trains": False,
            },
        )
    ]


def test_import_blueprint_forwards_data() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "import_blueprint", data="0eA=")
    assert bridge.calls == [("blueprint_import", {"data": "0eA="})]
