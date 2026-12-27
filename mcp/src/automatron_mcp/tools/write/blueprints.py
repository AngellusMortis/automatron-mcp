"""Blueprint write tools."""

from __future__ import annotations

from typing import Any

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def capture_blueprint(
    surface: str,
    area: dict[str, Any],
    label: str = "Captured layout",
    *,
    include_tiles: bool = False,
    include_trains: bool = False,
) -> str:
    """
    Capture a layout, including sandbox surfaces, with.

    native blueprint settings.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("blueprint_capture", locals_to_params(locals()))


@server.tool()
async def import_blueprint(data: str) -> str:
    """
    Import an exported blueprint or nested book into.

    bridge-owned storage.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("blueprint_import", {"data": data})
