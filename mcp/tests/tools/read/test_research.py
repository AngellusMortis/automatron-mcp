"""Tests for the research_status tool: forwards operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_research_status_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "research_status", technology="automation-science-pack")
    assert bridge.calls == [
        (
            "research_status",
            {"force": None, "technology": "automation-science-pack"},
        )
    ]


def test_research_status_defaults() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "research_status")
    assert bridge.calls == [("research_status", {"force": None, "technology": None})]
