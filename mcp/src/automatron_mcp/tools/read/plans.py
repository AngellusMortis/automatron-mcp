"""Read-only construction plan tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import PlanPreviewResult, PlanResult


@register(scope=Scope.READ)
async def inspect_plan(plan_id: str) -> PlanResult:
    """
    Read a persistent construction plan and its application.

    state.

    Returns
    -------
    PlanResult
        The tool result as a model.

    """
    return await invoke("plan_inspect", {"plan_id": plan_id}, PlanResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def preview_plan(plan_id: str, seconds: int = 60) -> PlanPreviewResult:
    """
    Draw temporary footprint overlays. Does not create ghosts.

    or start robot construction.

    Returns
    -------
    PlanPreviewResult
        The tool result as a model.

    """
    return await invoke("plan_preview", locals_to_params(locals()), PlanPreviewResult)  # type: ignore[return-value]
