"""Tests for the research_status tool: forwards operation/params."""

from __future__ import annotations

from automatron_mcp.types import ResearchStatusResult, ResearchTrigger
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


def test_research_status_triggers_round_trip() -> None:
    result = ResearchStatusResult.model_validate(
        {
            "triggers": [
                {
                    "name": "steel-processing",
                    "item": "steel-plate",
                    "need": 20,
                    "done": 13,
                    "researched": False,
                }
            ],
            "technology": {
                "name": "steel-processing",
                "trigger": {
                    "name": "steel-processing",
                    "item": "steel-plate",
                    "need": 20,
                    "done": 13,
                    "researched": False,
                },
            },
        }
    )
    assert isinstance(result.triggers[0], ResearchTrigger)
    assert result.triggers[0].done == result.triggers[0].need - 7
    assert result.technology is not None
    assert result.technology.trigger is not None
    assert result.technology.trigger.item == "steel-plate"
    assert ResearchStatusResult.model_validate({}).triggers == []
