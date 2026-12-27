"""Player entity configuration tools."""

from __future__ import annotations

from typing import Any

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def configure_entity(
    unit_number: int | None = None,
    name: str | None = None,
    position: dict[str, float] | None = None,
    surface: str | None = None,
    recipe: str | None = None,
    *,
    rotate: bool = False,
    direction: int | None = None,
    station_name: str | None = None,
    control_parameters: dict[str, Any] | None = None,
) -> str:
    """
    Configure a nearby machine, station or control behavior.

    using native entity methods.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("configure_entity", locals_to_params(locals()))
