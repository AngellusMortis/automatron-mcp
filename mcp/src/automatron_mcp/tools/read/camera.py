"""Camera tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def request_camera_shot(
    preset: Literal["detail", "work", "overview", "survey"] | None = None,
    resolution: str | None = None,
    *,
    show_entity_info: bool | None = None,
) -> str:
    """
    Take a consented remote screenshot through a human.

    player's engineer camera.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("camera_shot", locals_to_params(locals()))
