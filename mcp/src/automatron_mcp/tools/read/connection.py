"""
Connection tools: ping, status and health.

Always registered, before RCON connects: they are how a client learns
the server is up and which tools a connection has secured. Every other
tool is added by ``scopes`` once RCON is reachable.
"""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke
from automatron_mcp.types import HealthResult, PingResult, ServerStatusResult


@register(scope=Scope.READ, always_enabled=True)
async def automatron_ping() -> PingResult:
    """
    Check the connection, game version and supported operations.

    Returns
    -------
    PingResult
        The tool result as a model.

    """
    return await invoke("ping", model=PingResult)  # type: ignore[return-value]


@register(scope=Scope.READ, always_enabled=True)
async def server_status() -> ServerStatusResult:
    """
    Read server status: tick, pause, speed, players, mods, difficulty.

    and evolution. Adapted from Factorio MCP Server 1.0.3 (chengjiang,
    GPLv3) — idea only, no code copied.

    Returns
    -------
    ServerStatusResult
        The tool result as a model.

    """
    return await invoke("server_status", model=ServerStatusResult)  # type: ignore[return-value]


@register(scope=Scope.READ, always_enabled=True)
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
