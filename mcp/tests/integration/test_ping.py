"""E2E: MCP discovery, ping, world and agent_status."""

from __future__ import annotations

from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from tests.integration.conftest import MCPClient

TOOL_COUNT = 37


def test_list_tools_discovers_every_tool(mcp: MCPClient) -> None:
    names = [tool["name"] for tool in mcp.list_tools()]
    assert "automatron_ping" in names
    assert "move_to" in names
    assert "request_camera_shot" in names
    assert len(names) == TOOL_COUNT


def test_automatron_ping_reports_version_and_capabilities(mcp: MCPClient) -> None:
    ping = mcp.call("automatron_ping")
    assert ping["ok"] is True
    result = ping["result"]
    assert isinstance(result["version"], str)
    assert result["version"]
    assert isinstance(result["factorio_version"], str)
    assert result["factorio_version"]
    assert isinstance(result["connected_players"], int)
    capabilities = result["capabilities"]
    assert isinstance(capabilities, list)
    assert capabilities
    assert capabilities == sorted(capabilities)
    assert "ping" in capabilities
    assert "move_to" in capabilities


def test_get_world_lists_nauvis(mcp: MCPClient) -> None:
    world = mcp.call("get_world")["result"]
    names = [surface["name"] for surface in world["surfaces"]]
    assert "nauvis" in names
    assert isinstance(world["forces"], list)
    assert world["forces"]
    assert isinstance(world["tick"], int)
    assert isinstance(world["game_speed"], (int, float))


def test_get_agent_status_reports_live_engineer(mcp: MCPClient) -> None:
    status = mcp.call("get_agent_status")["result"]
    assert isinstance(status["unit_number"], int)
    assert status["surface"] == "nauvis"
    assert isinstance(status["position"], dict)
    assert "x" in status["position"]
    assert "y" in status["position"]
    assert isinstance(status["health"], (int, float))
    # get_contents() returns a name -> count map, empty when bare
    assert isinstance(status["inventory"], dict)
