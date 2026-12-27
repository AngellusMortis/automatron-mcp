"""Research write tools."""

from __future__ import annotations

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def research(start: str | None = None, force: str = "player") -> str:
    """
    Read research and available technologies; optionally.

    queue a technology normally.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("research", locals_to_params(locals()))
