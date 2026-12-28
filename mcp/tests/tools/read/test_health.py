"""Tests for the self-test tool: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import HealthResult
from tests.conftest import FakeBridge, run_tool


def test_health_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "health") == HealthResult()
    assert bridge.calls == [("health", None)]
