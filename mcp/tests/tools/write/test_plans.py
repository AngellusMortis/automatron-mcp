"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_create_plan_forwards() -> None:
    bridge = FakeBridge()
    components = [{"ref": "bp-1", "position": {"x": 1, "y": 2}}]
    run_tool(bridge, "create_plan", surface="nauvis", components=components)
    assert bridge.calls == [
        (
            "plan_create",
            {
                "surface": "nauvis",
                # locals_to_params dumps PlanComponentInput models.
                "components": [
                    {
                        "ref": "bp-1",
                        "position": {"x": 1.0, "y": 2.0},
                        "direction": 0,
                        "label": None,
                    }
                ],
                "label": "Construction plan",
            },
        )
    ]


def test_apply_plan_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "apply_plan", plan_id="plan-1", mode="ghosts")
    assert bridge.calls == [("plan_apply", {"plan_id": "plan-1", "mode": "ghosts"})]
