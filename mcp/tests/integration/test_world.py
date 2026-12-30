"""E2E: read-only world tools — observe, prototypes, recipes, research, trains."""

from __future__ import annotations

from typing import TYPE_CHECKING

from automatron_mcp.types import (
    ObserveResult,
    PlayerStatusResult,
    PrototypesResult,
    RecipesResult,
    ResearchResult,
    TrainsResult,
)

if TYPE_CHECKING:
    from tests.integration.conftest import Session


def test_observe_finds_the_engineer(mcp: Session) -> None:
    status = mcp.call("get_player_status")
    assert isinstance(status, PlayerStatusResult)
    observed = mcp.call("observe", position=status.position.model_dump(), radius=2)
    assert isinstance(observed, ObserveResult)
    assert observed.surface == "nauvis"
    assert observed.total >= 1
    assert any(e.unit_number == status.unit_number for e in observed.entities)


def test_list_prototypes_finds_stone_furnace(mcp: Session) -> None:
    result = mcp.call("list_prototypes", kind="entity", query="stone-furnace")
    assert isinstance(result, PrototypesResult)
    assert result.total >= 1
    assert all("stone-furnace" in p.name for p in result.prototypes)


def test_list_recipes_finds_iron_gear_wheel(mcp: Session) -> None:
    result = mcp.call("list_recipes", query="iron-gear-wheel")
    assert isinstance(result, RecipesResult)
    assert result.total == 1
    assert result.recipes[0].name == "iron-gear-wheel"
    assert result.recipes[0].enabled is True


def test_research_reports_available_technologies(mcp: Session) -> None:
    result = mcp.call("research")
    assert isinstance(result, ResearchResult)
    assert isinstance(result.available, list)
    assert isinstance(result.progress, float)


def test_trains_lists_no_trains_on_an_empty_map(mcp: Session) -> None:
    result = mcp.call("trains")
    assert isinstance(result, TrainsResult)
    # An empty Lua array serializes as {} over JSON, not [].
    assert result.trains in ([], {})
