"""Blueprint read tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    Area,
    BlueprintCatalogResult,
    BlueprintExportResult,
    BlueprintInspectResult,
    FindSitesResult,
)


@register(scope=Scope.READ)
async def blueprint_catalog(
    ref: str | None = None,
    query: str | None = None,
    *,
    recursive: bool = False,
    offset: int = 0,
    limit: int = 100,
) -> BlueprintCatalogResult:
    """
    Browse player/game libraries, nested books, inventory.

    and captured blueprints.

    Returned references identify exact records. Search RAILS
    or a project label with query. Original library records
    are never modified.

    Returns
    -------
    BlueprintCatalogResult
        The tool result as a model.

    """
    return await invoke(
        "blueprint_catalog", locals_to_params(locals()), BlueprintCatalogResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def export_blueprint(ref: str) -> BlueprintExportResult:
    """
    Export an exact blueprint or book record as a standard.

    Factorio string.

    Returns
    -------
    BlueprintExportResult
        The tool result as a model.

    """
    return await invoke("blueprint_export", {"ref": ref}, BlueprintExportResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def inspect_blueprint(
    ref: str,
    *,
    include_entities: bool = False,
) -> BlueprintInspectResult:
    """
    Read footprint, quantities, stations, grid snapping.

    and optional full native entities.

    Returns
    -------
    BlueprintInspectResult
        The tool result as a model.

    """
    return await invoke(
        "blueprint_inspect", locals_to_params(locals()), BlueprintInspectResult
    )  # type: ignore[return-value]


@register(scope=Scope.READ)
async def find_sites(
    ref: str,
    surface: str,
    area: Area,
    direction: int = 0,
    step: int = 32,
    *,
    allow_resources: bool = False,
    offset: int = 0,
    limit: int = 200,
) -> FindSitesResult:
    """
    Find candidate footprints without existing structures,.

    water or cliffs.

    This is terrain screening. Plan rail approaches, grid
    alignment, utilities and future expansion separately from
    the returned footprints, using the user's blueprint
    standards.

    Returns
    -------
    FindSitesResult
        The tool result as a model.

    """
    return await invoke("find_sites", locals_to_params(locals()), FindSitesResult)  # type: ignore[return-value]
