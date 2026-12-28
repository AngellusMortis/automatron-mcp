"""Metrics tools: read server, performance, memory and entity census."""

from __future__ import annotations

import resource

from automatron_mcp.server import invoke, server
from automatron_mcp.types import (
    EntityMetricsResult,
    MemoryMetricsResult,
    PerformanceMetricsResult,
    ServerStatusResult,
)


@server.tool()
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


@server.tool()
async def performance_metrics() -> PerformanceMetricsResult:
    """
    Read UPS, game speed and tick pause state.

    UPS is ticks per wall-clock second over a short rolling window
    kept by the mod, so it is nil until two samples exist.

    Returns
    -------
    PerformanceMetricsResult
        The tool result as a model.

    """
    return await invoke("performance_metrics", model=PerformanceMetricsResult)  # type: ignore[return-value]


@server.tool()
async def memory_metrics() -> MemoryMetricsResult:
    """
    Read connected players, surface chunk counts and research queues.

    Host RSS is read Python-side from ``resource.getrusage`` and
    added to the mod's census, because the Lua sandbox cannot see it.

    Returns
    -------
    MemoryMetricsResult
        The tool result as a model.

    """
    result = await invoke("memory_metrics", model=MemoryMetricsResult)  # type: ignore[return-value]
    result.host_rss_bytes = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss * 1024
    return result


@server.tool()
async def entity_metrics() -> EntityMetricsResult:
    """
    Read a per-surface entity census: total, top types and top forces.

    Returns
    -------
    EntityMetricsResult
        The tool result as a model.

    """
    return await invoke("entity_metrics", model=EntityMetricsResult)  # type: ignore[return-value]
