"""E2E: preflight_action, place_entity, inspect_entity, inspect_flow.

Positions are relative to the engineer's current position (a previous
test may have moved it), and each placement uses a fresh offset so the
tests do not collide with each other.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

from automatron_mcp.types import (
    Entity,
    InspectFlowResult,
    PlaceEntityResult,
    PlayerStatusResult,
    PreflightResult,
)

if TYPE_CHECKING:
    from tests.integration.conftest import Session

# the engineer starts with an empty inventory, so give it a furnace via
# execute_lua (the admin escape hatch) before placing one.
GIVE = (
    "remote.call('automatron-mcp', 'get_agent')"
    ".get_main_inventory().insert{name='stone-furnace', count=1}"
)

PLACEMENT_TOLERANCE = 1.5


def test_preflight_rejects_a_placement_with_no_stock(mcp: Session) -> None:
    agent = mcp.call("get_player_status")
    assert isinstance(agent, PlayerStatusResult)
    result = mcp.call(
        "preflight_action",
        kind="place",
        item="steel-furnace",
        position={"x": agent.position.x + 4, "y": agent.position.y + 4},
    )
    assert isinstance(result, PreflightResult)
    assert result.can_now is False
    assert result.reason == "missing_item"


def test_preflight_approves_a_stocked_placement(mcp: Session) -> None:
    mcp.call("execute_lua", code=GIVE)
    agent = mcp.call("get_player_status")
    assert isinstance(agent, PlayerStatusResult)
    # a distinct offset from the place tests, which leave furnaces behind
    result = mcp.call(
        "preflight_action",
        kind="place",
        item="stone-furnace",
        position={"x": agent.position.x, "y": agent.position.y + 4},
    )
    assert isinstance(result, PreflightResult)
    assert result.can_now is True
    assert result.reason == "ok"
    assert result.checks.stock is True
    assert result.checks.placement is True


def test_place_entity_places_a_furnace(mcp: Session) -> None:
    mcp.call("execute_lua", code=GIVE)
    agent = mcp.call("get_player_status")
    assert isinstance(agent, PlayerStatusResult)
    position = {"x": agent.position.x - 4, "y": agent.position.y}
    placed = mcp.call("place_entity", item="stone-furnace", position=position)
    assert isinstance(placed, PlaceEntityResult)
    assert placed.name == "stone-furnace"
    assert isinstance(placed.unit_number, int)
    assert abs(placed.position.x - position["x"]) < PLACEMENT_TOLERANCE
    assert abs(placed.position.y - position["y"]) < PLACEMENT_TOLERANCE


def test_inspect_entity_returns_detailed_data(mcp: Session) -> None:
    mcp.call("execute_lua", code=GIVE)
    agent = mcp.call("get_player_status")
    assert isinstance(agent, PlayerStatusResult)
    placed = mcp.call(
        "place_entity",
        item="stone-furnace",
        position={"x": agent.position.x - 2, "y": agent.position.y + 2},
    )
    assert isinstance(placed, PlaceEntityResult)
    detail = mcp.call("inspect_entity", unit_number=placed.unit_number)
    assert isinstance(detail, Entity)
    assert detail.name == "stone-furnace"
    assert detail.type == "furnace"
    assert isinstance(detail.health, float)
    assert isinstance(detail.inventories, list)


def test_inspect_flow_reports_no_transport_for_a_furnace(mcp: Session) -> None:
    mcp.call("execute_lua", code=GIVE)
    agent = mcp.call("get_player_status")
    assert isinstance(agent, PlayerStatusResult)
    placed = mcp.call(
        "place_entity",
        item="stone-furnace",
        position={"x": agent.position.x + 2, "y": agent.position.y - 2},
    )
    assert isinstance(placed, PlaceEntityResult)
    flow = mcp.call("inspect_flow", unit_number=placed.unit_number)
    assert isinstance(flow, InspectFlowResult)
    assert flow.transport.supported is False
    assert flow.fluids.supported in (True, False)
    assert flow.underground.supported is False
    assert flow.entity.name == "stone-furnace"
