"""Prototype, recipe and production-reading tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def list_prototypes(
    kind: Literal["entity", "item", "recipe", "technology", "tile"] = "entity",
    query: str | None = None,
    offset: int = 0,
    limit: int = 100,
) -> str:
    """
    Discover installed base, expansion and mod prototypes.

    by name.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("prototypes", locals_to_params(locals()))


@server.tool()
async def list_recipes(
    query: str | None = None,
    *,
    include_locked: bool = False,
    offset: int = 0,
    limit: int = 50,
) -> str:
    """
    Read real recipe ingredients, products, category, energy.

    and research availability.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("recipes", locals_to_params(locals()))


@server.tool()
async def production_stats(
    item: str,
    force: str | None = None,
    surface: str | None = None,
) -> str:
    """
    Read per-surface production and consumption flow counts for an item.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("production_stats", locals_to_params(locals()))


@server.tool()
async def attention(
    surface: str | None = None,
    force: str | None = None,
    position: dict[str, float] | None = None,
    radius: float | None = None,
    limit: int = 20,
    scan_cap: int = 2500,
) -> str:
    """
    Compact, attention-focused perception.

    Machine status summary, nearest-first action list, power grid
    health, research state, game phase, and ghost and deconstruction
    counts.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("attention", locals_to_params(locals()))


@server.tool()
async def plan_production(
    item: str,
    rate: float = 10,
    force: str | None = None,
) -> str:
    """
    Plan production of an item at a rate, read-only.

    Returns a dependency tree, missing research path, buildable
    machine choice and rate-based machine counts.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("plan_production", locals_to_params(locals()))
