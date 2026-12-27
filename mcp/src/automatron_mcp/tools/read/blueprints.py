"""Blueprint read tools."""

from __future__ import annotations

from typing import Any

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def blueprint_catalog(
    ref: str | None = None,
    query: str | None = None,
    *,
    recursive: bool = False,
    offset: int = 0,
    limit: int = 100,
) -> str:
    """
    Browse player/game libraries, nested books, inventory.

    and captured blueprints.

    Returned references identify exact records. Search RAILS
    or a project label with query. Original library records
    are never modified.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("blueprint_catalog", locals_to_params(locals()))


@server.tool()
async def export_blueprint(ref: str) -> str:
    """
    Export an exact blueprint or book record as a standard.

    Factorio string.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("blueprint_export", {"ref": ref})


@server.tool()
async def inspect_blueprint(
    ref: str,
    *,
    include_entities: bool = False,
) -> str:
    """
    Read footprint, quantities, stations, grid snapping.

    and optional full native entities.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("blueprint_inspect", locals_to_params(locals()))


@server.tool()
async def find_sites(
    ref: str,
    surface: str,
    area: dict[str, Any],
    direction: int = 0,
    step: int = 32,
    *,
    allow_resources: bool = False,
    offset: int = 0,
    limit: int = 200,
) -> str:
    """
    Find candidate footprints without existing structures,.

    water or cliffs.

    This is terrain screening. Plan rail approaches, grid
    alignment, utilities and future expansion separately from
    the returned footprints, using the user's blueprint
    standards.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("find_sites", locals_to_params(locals()))
