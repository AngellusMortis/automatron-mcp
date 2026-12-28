"""Self-test tool: run the mod's built-in checks over RCON."""

from __future__ import annotations

from automatron_mcp.server import invoke, server
from automatron_mcp.types import HealthResult


@server.tool()
async def health() -> HealthResult:
    """
    Run the mod's built-in checks: JSON round-trip, operation registry.

    and the metrics and control operations. Read-only: it only calls
    operations and reports.

    Returns
    -------
    HealthResult
        The tool result as a model.

    """
    return await invoke("health", model=HealthResult)  # type: ignore[return-value]
