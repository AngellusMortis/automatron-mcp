"""E2E: read-only world tools — observe, prototypes, recipes, research, trains."""

from __future__ import annotations

from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from tests.integration.conftest import MCPClient


def test_observe_finds_the_engineer(mcp: MCPClient) -> None:
    status = mcp.call("get_agent_status")["result"]
    observed = mcp.call("observe", position=status["position"], radius=2)["result"]
    assert observed["surface"] == "nauvis"
    assert observed["total"] >= 1
    assert any(e["unit_number"] == status["unit_number"] for e in observed["entities"])


def test_list_prototypes_finds_stone_furnace(mcp: MCPClient) -> None:
    result = mcp.call("list_prototypes", kind="entity", query="stone-furnace")["result"]
    assert result["total"] >= 1
    assert all("stone-furnace" in p["name"] for p in result["prototypes"])


def test_list_recipes_finds_iron_gear_wheel(mcp: MCPClient) -> None:
    result = mcp.call("list_recipes", query="iron-gear-wheel")["result"]
    assert result["total"] == 1
    assert result["recipes"][0]["name"] == "iron-gear-wheel"
    assert result["recipes"][0]["enabled"] is True


def test_research_reports_available_technologies(mcp: MCPClient) -> None:
    result = mcp.call("research")["result"]
    assert isinstance(result["available"], list)
    assert isinstance(result["progress"], (int, float))


def test_trains_lists_no_trains_on_an_empty_map(mcp: MCPClient) -> None:
    result = mcp.call("trains")["result"]
    # An empty Lua array serializes as {} over JSON, not [].
    assert result["trains"] in ([], {})
