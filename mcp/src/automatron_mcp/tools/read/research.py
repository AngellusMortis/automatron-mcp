"""Research status tool: current research, queue and availability."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import ResearchStatusResult


@register(scope=Scope.READ)
async def research_status(
    force: str | None = None,
    technology: str | None = None,
) -> ResearchStatusResult:
    """
    Report what is being researched, the queue, and what can be researched now.

    Returns
    -------
    ResearchStatusResult
        The research status.

    """
    return await invoke(
        "research_status", locals_to_params(locals()), ResearchStatusResult
    )  # type: ignore[return-value]
