"""Construction plan write tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import PlanApplyResult, PlanComponentInput, PlanResult


@register(scope=Scope.WRITE)
async def create_plan(
    surface: str, components: list[PlanComponentInput], label: str = "Construction plan"
) -> PlanResult:
    """
    Freeze an ordered plan of native blueprints without.

    building anything.

    Each component is {ref,position:{x,y},direction:0|4|8|12,
    label?}. Include factory blocks, stations, signals and
    rail book segments in one plan.

    Returns
    -------
    PlanResult
        The tool result as a model.

    """
    return await invoke("plan_create", locals_to_params(locals()), PlanResult)  # type: ignore[return-value]


@register(scope=Scope.WRITE)
async def apply_plan(plan_id: str, mode: Literal["ghosts"]) -> PlanApplyResult:
    """
    Place a plan as native ghosts. Supplied construction.

    robots can build them immediately.

    Use only when the assigned task authorizes placing ghosts.
    Normal placement does not force deconstruction. Real
    construction uses the existing factory's normal materials.

    Returns
    -------
    PlanApplyResult
        The tool result as a model.

    """
    return await invoke("plan_apply", locals_to_params(locals()), PlanApplyResult)  # type: ignore[return-value]
