"""Prototype, recipe and production-reading tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    AttentionResult,
    BeltRouteResult,
    PlanProductionResult,
    Position,
    ProductionSampleResult,
    ProductionStatsResult,
    PrototypesResult,
    RecipesResult,
)


@register(scope=Scope.READ)
async def list_prototypes(
    kind: Literal["entity", "item", "recipe", "technology", "tile"] = "entity",
    query: str | None = None,
    offset: int = 0,
    limit: int = 100,
) -> PrototypesResult:
    """
    Discover installed base, expansion and mod prototypes.

    by name.

    Returns
    -------
    PrototypesResult
        The tool result as a model.

    """
    return await invoke("prototypes", locals_to_params(locals()), PrototypesResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def list_recipes(
    query: str | None = None,
    *,
    include_locked: bool = False,
    offset: int = 0,
    limit: int = 50,
) -> RecipesResult:
    """
    Read real recipe ingredients, products, category, energy.

    and research availability.

    Returns
    -------
    RecipesResult
        The tool result as a model.

    """
    return await invoke("recipes", locals_to_params(locals()), RecipesResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def production_stats(
    item: str,
    force: str | None = None,
    surface: str | None = None,
    window: str | int | None = None,
) -> ProductionStatsResult:
    """
    Read per-surface production and consumption flow counts for an item.

    Returns
    -------
    ProductionStatsResult
        The tool result as a model.

    """
    return await invoke(
        "production_stats", locals_to_params(locals()), ProductionStatsResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def attention(
    surface: str | None = None,
    force: str | None = None,
    position: Position | None = None,
    radius: float | None = None,
    limit: int = 20,
    scan_cap: int = 2500,
    *,
    initiative: bool = False,
) -> AttentionResult:
    """
    Compact, attention-focused perception.

    Machine status summary, nearest-first action list, power grid
    health, research state, game phase, and ghost and deconstruction
    counts. With ``initiative`` set, the result also carries
    queueable research, a lab count and buildable ghosts.

    Returns
    -------
    AttentionResult
        The tool result as a model.

    """
    return await invoke("attention", locals_to_params(locals()), AttentionResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def production_sample(
    item: str,
    force: str | None = None,
    surface: str | None = None,
    window: str | None = None,
) -> ProductionSampleResult:
    """
    Sample production/consumption flow for an item over a window.

    Returns the delta since the last sample, stored as a baseline.

    Returns
    -------
    ProductionSampleResult
        The sampled delta.

    """
    return await invoke(
        "production_sample", locals_to_params(locals()), ProductionSampleResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def belt_route(
    from_position: Position,
    to_position: Position,
    surface: str | None = None,
) -> BeltRouteResult:
    """
    Return a straight-line belt route between two positions, read-only.

    Returns
    -------
    BeltRouteResult
        The belt segments and gaps.

    """
    return await invoke("belt_route", locals_to_params(locals()), BeltRouteResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def plan_production(
    item: str,
    rate: float = 10,
    force: str | None = None,
) -> PlanProductionResult:
    """
    Plan production of an item at a rate, read-only.

    Returns a dependency tree, missing research path, buildable
    machine choice and rate-based machine counts.

    Returns
    -------
    PlanProductionResult
        The tool result as a model.

    """
    return await invoke(
        "plan_production", locals_to_params(locals()), PlanProductionResult
    )  # type: ignore[return-value]
