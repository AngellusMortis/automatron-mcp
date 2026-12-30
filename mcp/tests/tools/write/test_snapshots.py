"""Tests for the snapshot write tool: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import SnapshotResult
from tests.conftest import FakeBridge, run_tool


def test_create_snapshot_forwards_label() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "create_snapshot", label="before") == SnapshotResult()
    assert bridge.calls == [("snapshot_create", {"label": "before"})]
