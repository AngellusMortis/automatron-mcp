"""Platforms tool: space platforms, their state and hub stocks."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke
from automatron_mcp.types import PlatformsResult


@register(scope=Scope.READ)
async def list_platforms() -> PlatformsResult:
    """
    List every space platform: state, position, speed, damage and hub stocks.

    Returns
    -------
    PlatformsResult
        The platforms.

    """
    return await invoke("list_platforms", model=PlatformsResult)  # type: ignore[return-value]
