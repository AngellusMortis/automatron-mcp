"""Construction plan write tools."""

from __future__ import annotations

from typing import Any, Literal

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def create_plan(
    surface: str, components: list[dict[str, Any]], label: str = "Construction plan"
) -> str:
    """
    Freeze an ordered plan of native blueprints without.

    building anything.

    Each component is {ref,position:{x,y},direction:0|4|8|12,
    label?}. Include factory blocks, stations, signals and
    rail book segments in one plan.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("plan_create", locals_to_params(locals()))


@server.tool()
async def apply_plan(plan_id: str, mode: Literal["ghosts"]) -> str:
    """
    Place a plan as native ghosts. Supplied construction.

    robots can build them immediately.

    Use only when the assigned task authorizes placing ghosts.
    Normal placement does not force deconstruction. Real
    construction uses the existing factory's normal materials.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("plan_apply", locals_to_params(locals()))
