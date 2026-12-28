"""Blueprint write tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import Area, BlueprintInspectResult, BlueprintRecord


@register(scope=Scope.WRITE)
async def capture_blueprint(
    surface: str,
    area: Area,
    label: str = "Captured layout",
    *,
    include_tiles: bool = False,
    include_trains: bool = False,
) -> BlueprintRecord:
    """
    Capture a layout, including sandbox surfaces, with.

    native blueprint settings.

    Returns
    -------
    BlueprintRecord
        The tool result as a model.

    """
    return await invoke(
        "blueprint_capture", locals_to_params(locals()), BlueprintRecord
    )  # type: ignore[return-value]


@register(scope=Scope.WRITE)
async def import_blueprint(data: str) -> BlueprintInspectResult:
    """
    Import an exported blueprint or nested book into.

    bridge-owned storage.

    Returns
    -------
    BlueprintInspectResult
        The tool result as a model.

    """
    return await invoke("blueprint_import", {"data": data}, BlueprintInspectResult)  # type: ignore[return-value]
