"""E2E: MCP discovery, ping, world and player_status."""

from __future__ import annotations

from typing import TYPE_CHECKING

from automatron_mcp.types import (
    PingResult,
    PlayerStatusResult,
    WorldResult,
)

if TYPE_CHECKING:
    from tests.integration.conftest import Session

TOOL_COUNT = 103


def test_list_tools_discovers_every_tool(mcp: Session) -> None:
    names = [tool.name for tool in mcp.list_tools()]
    assert "automatron_ping" in names
    assert "move_to" in names
    assert "request_camera_shot" in names
    assert len(names) == TOOL_COUNT


def test_automatron_ping_reports_version_and_capabilities(mcp: Session) -> None:
    ping = mcp.call("automatron_ping")
    assert isinstance(ping, PingResult)
    assert ping.version
    assert ping.factorio_version
    assert isinstance(ping.connected_players, int)
    assert ping.capabilities
    assert ping.capabilities == sorted(ping.capabilities)
    assert "ping" in ping.capabilities
    assert "move_to" in ping.capabilities


def test_get_world_lists_nauvis(mcp: Session) -> None:
    world = mcp.call("get_world")
    assert isinstance(world, WorldResult)
    assert "nauvis" in [surface.name for surface in world.surfaces]
    assert world.forces
    assert isinstance(world.tick, int)
    assert isinstance(world.game_speed, float)


def test_get_player_status_reports_live_engineer(mcp: Session) -> None:
    status = mcp.call("get_player_status")
    assert isinstance(status, PlayerStatusResult)
    assert isinstance(status.unit_number, int)
    assert status.surface == "nauvis"
    assert isinstance(status.position.x, float)
    assert isinstance(status.position.y, float)
    assert isinstance(status.health, float)
    # get_contents() returns a list of stacks, empty when bare
    assert isinstance(status.inventory, list)
