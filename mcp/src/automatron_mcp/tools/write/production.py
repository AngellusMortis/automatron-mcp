"""Research write tools."""

from __future__ import annotations

from automatron_mcp.server import invoke, locals_to_params, server
from automatron_mcp.types import ResearchResult


@server.tool()
async def research(start: str | None = None, force: str = "player") -> ResearchResult:
    """
    Read research and available technologies; optionally.

    queue a technology normally.

    Returns
    -------
    ResearchResult
        The tool result as a model.

    """
    return await invoke("research", locals_to_params(locals()), ResearchResult)  # type: ignore[return-value]
