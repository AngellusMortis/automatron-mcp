"""Read-only construction plan tools."""

from __future__ import annotations

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def inspect_plan(plan_id: str) -> str:
    """
    Read a persistent construction plan and its application.

    state.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("plan_inspect", {"plan_id": plan_id})


@server.tool()
async def preview_plan(plan_id: str, seconds: int = 60) -> str:
    """
    Draw temporary footprint overlays. Does not create ghosts.

    or start robot construction.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("plan_preview", locals_to_params(locals()))
