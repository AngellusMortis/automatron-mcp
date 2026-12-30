"""E2E: action tools — move_to, cancel_action, shoot_at, respawn_player."""

from __future__ import annotations

from typing import TYPE_CHECKING

from automatron_mcp.types import (
    ActionStatusResult,
    CancelActionResult,
    MoveToResult,
    PlayerStatusResult,
    RespawnPlayerResult,
    ShootAtResult,
)

if TYPE_CHECKING:
    from tests.integration.conftest import Session

WITHIN = 0.5
DISTANCE = 8


def test_move_to_walks_the_engineer_to_the_goal(mcp: Session) -> None:
    start = mcp.call("get_player_status")
    assert isinstance(start, PlayerStatusResult)
    goal_x = start.position.x + DISTANCE
    goal_y = start.position.y
    started = mcp.call(
        "move_to", x=goal_x, y=goal_y, within=WITHIN, timeout_seconds=120
    )
    assert isinstance(started, MoveToResult)
    assert started.status == "running"
    assert started.action_id

    while True:
        status = mcp.call("get_action_status", action_id=started.action_id)
        assert isinstance(status, ActionStatusResult)
        if status.status == "succeeded":
            break
        mcp.pause(0.5)
    after = mcp.call("get_player_status")
    assert isinstance(after, PlayerStatusResult)
    assert abs(after.position.x - goal_x) <= WITHIN
    assert abs(after.position.y - goal_y) <= WITHIN


def test_cancel_action_stops_a_move(mcp: Session) -> None:
    start = mcp.call("get_player_status")
    assert isinstance(start, PlayerStatusResult)
    started = mcp.call(
        "move_to",
        x=start.position.x + DISTANCE,
        y=start.position.y,
        timeout_seconds=120,
    )
    assert isinstance(started, MoveToResult)
    cancelled = mcp.call("cancel_action")
    assert isinstance(cancelled, CancelActionResult)
    assert cancelled.status == "cancelled"

    while True:
        status = mcp.call("get_action_status", action_id=started.action_id)
        assert isinstance(status, ActionStatusResult)
        if status.status == "cancelled":
            break
        mcp.pause(0.5)


def test_shoot_at_completes_and_succeeds(mcp: Session) -> None:
    start = mcp.call("get_player_status")
    assert isinstance(start, PlayerStatusResult)
    started = mcp.call(
        "shoot_at",
        position={"x": start.position.x + 4, "y": start.position.y},
        seconds=2,
    )
    assert isinstance(started, ShootAtResult)
    assert started.status == "running"

    while True:
        status = mcp.call("get_action_status", action_id=started.action_id)
        assert isinstance(status, ActionStatusResult)
        if status.status == "succeeded":
            break
        mcp.pause(0.5)


def test_respawn_player_is_a_no_op_while_alive(mcp: Session) -> None:
    result = mcp.call("respawn_player")
    assert isinstance(result, RespawnPlayerResult)
    assert result.respawned is False
    assert isinstance(result.unit_number, int)
