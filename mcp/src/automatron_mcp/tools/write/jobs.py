"""Blueprint job write tools: make, prepare and deploy."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import JobResult, Position


@register(scope=Scope.WRITE)
async def make_blueprint(
    name: str,
    entities: list[dict[str, object]],
    surface: str | None = None,
    position: Position | None = None,
) -> JobResult:
    """
    Create a blueprint job from a list of entity placements.

    Returns
    -------
    JobResult
        The new job.

    """
    return await invoke("make_blueprint", locals_to_params(locals()), JobResult)  # type: ignore[return-value]


@register(scope=Scope.WRITE)
async def prepare_blueprint(
    job_id: int,
    ref: str | None = None,
) -> JobResult:
    """
    Resolve a blueprint job into a ready-to-deploy record.

    Returns
    -------
    JobResult
        The prepared job.

    """
    return await invoke("prepare_blueprint", locals_to_params(locals()), JobResult)  # type: ignore[return-value]


@register(scope=Scope.WRITE)
async def deploy_ghosts(
    job_id: int,
    surface: str | None = None,
    position: Position | None = None,
) -> JobResult:
    """
    Place a prepared blueprint job as ghosts.

    Returns
    -------
    JobResult
        The deployed job.

    """
    return await invoke("deploy_ghosts", locals_to_params(locals()), JobResult)  # type: ignore[return-value]
