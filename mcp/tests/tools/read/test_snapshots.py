"""Tests for the snapshot tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import (
    SnapshotDiffResult,
    SnapshotListResult,
    SnapshotResult,
)
from tests.conftest import FakeBridge, run_tool


def test_create_snapshot_forwards_label() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "create_snapshot", label="before") == SnapshotResult()
    assert bridge.calls == [("snapshot_create", {"label": "before"})]


def test_list_snapshots_forwards_limit() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "list_snapshots") == SnapshotListResult()
    assert bridge.calls == [("snapshot_list", {"limit": 50})]


def test_diff_snapshots_forwards_ids() -> None:
    bridge = FakeBridge()
    result = run_tool(bridge, "diff_snapshots", id=1, other_id=2)
    assert result == SnapshotDiffResult()
    assert bridge.calls == [("snapshot_diff", {"id": 1, "other_id": 2})]
