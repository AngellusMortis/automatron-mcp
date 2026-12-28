"""Player entity configuration tools."""

from __future__ import annotations

from typing import Any

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import ConfigureEntityResult, Position


@register(scope=Scope.PLAYER)
async def configure_entity(
    unit_number: int | None = None,
    name: str | None = None,
    position: Position | None = None,
    surface: str | None = None,
    recipe: str | None = None,
    *,
    rotate: bool = False,
    direction: int | None = None,
    station_name: str | None = None,
    # dict[str, Any]: free-form control behavior; typed by the mod.
    control_parameters: dict[str, Any] | None = None,
) -> ConfigureEntityResult:
    """
    Configure a nearby machine, station or control behavior.

    using native entity methods.

    Returns
    -------
    ConfigureEntityResult
        The tool result as a model.

    """
    return await invoke(
        "configure_entity", locals_to_params(locals()), ConfigureEntityResult
    )  # type: ignore[return-value]
