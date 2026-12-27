"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_blueprint_catalog_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "blueprint_catalog", query="rail")
    assert bridge.calls == [
        (
            "blueprint_catalog",
            {
                "ref": None,
                "query": "rail",
                "recursive": False,
                "offset": 0,
                "limit": 100,
            },
        )
    ]


def test_export_blueprint_forwards_ref() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "export_blueprint", ref="bp-1")
    assert bridge.calls == [("blueprint_export", {"ref": "bp-1"})]


def test_inspect_blueprint_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "inspect_blueprint", ref="bp-1", include_entities=True)
    assert bridge.calls == [
        ("blueprint_inspect", {"ref": "bp-1", "include_entities": True})
    ]


def test_find_sites_forwards() -> None:
    bridge = FakeBridge()
    area = {"left_top": {"x": 0, "y": 0}, "right_bottom": {"x": 4, "y": 4}}
    run_tool(bridge, "find_sites", ref="bp-1", surface="nauvis", area=area)
    assert bridge.calls == [
        (
            "find_sites",
            {
                "ref": "bp-1",
                "surface": "nauvis",
                "area": area,
                "direction": 0,
                "step": 32,
                "allow_resources": False,
                "offset": 0,
                "limit": 200,
            },
        )
    ]
