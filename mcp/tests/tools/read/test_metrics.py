"""Tests for the metrics tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import (
    EntityMetricsResult,
    MemoryMetricsResult,
    PerformanceMetricsResult,
    ServerStatusResult,
)
from tests.conftest import FakeBridge, run_tool


def test_server_status_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "server_status") == ServerStatusResult()
    assert bridge.calls == [("server_status", None)]


def test_performance_metrics_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "performance_metrics") == PerformanceMetricsResult()
    assert bridge.calls == [("performance_metrics", None)]


def test_memory_metrics_forwards_no_params_and_adds_host_rss() -> None:
    bridge = FakeBridge()
    result = run_tool(bridge, "memory_metrics")
    assert isinstance(result, MemoryMetricsResult)
    assert result.host_rss_bytes is not None
    assert result.host_rss_bytes > 0
    assert bridge.calls == [("memory_metrics", None)]


def test_entity_metrics_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "entity_metrics") == EntityMetricsResult()
    assert bridge.calls == [("entity_metrics", None)]
