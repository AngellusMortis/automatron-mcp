"""Blueprint job read tools: inspect and history."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import FactoryHistoryResult, JobInspectResult


@register(scope=Scope.READ)
async def inspect_job(job_id: int) -> JobInspectResult:
    """
    Inspect one blueprint job's state, steps and errors.

    Returns
    -------
    JobInspectResult
        The job's state.

    """
    return await invoke("inspect_job", locals_to_params(locals()), JobInspectResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def factory_history(
    force: str | None = None,
    limit: int = 20,
) -> FactoryHistoryResult:
    """
    List the last blueprint jobs, newest first.

    Returns
    -------
    FactoryHistoryResult
        The job history.

    """
    return await invoke(
        "factory_history", locals_to_params(locals()), FactoryHistoryResult
    )  # type: ignore[return-value]
