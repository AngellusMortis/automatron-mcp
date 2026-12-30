"""Camera tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import CameraShotResult


@register(scope=Scope.PLAYER)
async def request_camera_shot(
    preset: Literal["detail", "work", "overview", "survey"] | None = None,
    resolution: str | None = None,
    *,
    show_entity_info: bool | None = None,
) -> CameraShotResult:
    """
    Take a consented remote screenshot through a human.

    player's Automatron camera.

    Returns
    -------
    CameraShotResult
        The tool result as a model.

    """
    return await invoke("camera_shot", locals_to_params(locals()), CameraShotResult)  # type: ignore[return-value]
