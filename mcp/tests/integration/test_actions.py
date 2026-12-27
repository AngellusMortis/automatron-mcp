"""E2E: action tools — move_to, cancel_action, shoot_at, respawn_agent."""

from __future__ import annotations

from tests.integration.conftest import MCPClient, wait_for

WITHIN = 0.5
DISTANCE = 8


def test_move_to_walks_the_engineer_to_the_goal(mcp: MCPClient) -> None:
    start = mcp.call("get_agent_status")["result"]
    goal = {"x": start["position"]["x"] + DISTANCE, "y": start["position"]["y"]}
    started = mcp.call(
        "move_to", x=goal["x"], y=goal["y"], within=WITHIN, timeout_seconds=120
    )["result"]
    assert started["status"] == "running"
    assert isinstance(started["action_id"], str)
    assert started["action_id"]

    def done() -> bool:
        status = mcp.call("get_action_status", action_id=started["action_id"])["result"]
        return status["status"] == "succeeded"  # type: ignore[ty:unsound-return]

    wait_for(done, timeout=60)
    after = mcp.call("get_agent_status")["result"]
    assert abs(after["position"]["x"] - goal["x"]) <= WITHIN
    assert abs(after["position"]["y"] - goal["y"]) <= WITHIN


def test_cancel_action_stops_a_move(mcp: MCPClient) -> None:
    start = mcp.call("get_agent_status")["result"]
    started = mcp.call(
        "move_to",
        x=start["position"]["x"] + DISTANCE,
        y=start["position"]["y"],
        timeout_seconds=120,
    )["result"]
    cancelled = mcp.call("cancel_action")["result"]
    assert cancelled["status"] == "cancelled"

    def done() -> bool:
        status = mcp.call("get_action_status", action_id=started["action_id"])["result"]
        return status["status"] == "cancelled"  # type: ignore[ty:unsound-return]

    wait_for(done, timeout=30)


def test_shoot_at_completes_and_succeeds(mcp: MCPClient) -> None:
    start = mcp.call("get_agent_status")["result"]
    started = mcp.call(
        "shoot_at",
        position={"x": start["position"]["x"] + 4, "y": start["position"]["y"]},
        seconds=2,
    )["result"]
    assert started["status"] == "running"

    def done() -> bool:
        status = mcp.call("get_action_status", action_id=started["action_id"])["result"]
        return status["status"] == "succeeded"  # type: ignore[ty:unsound-return]

    wait_for(done, timeout=60)


def test_respawn_agent_is_a_no_op_while_alive(mcp: MCPClient) -> None:
    result = mcp.call("respawn_agent")["result"]
    assert result["respawned"] is False
    assert isinstance(result["unit_number"], int)
