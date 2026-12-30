"""Snapshot read tools: list and diff world state."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    SnapshotDiffResult,
    SnapshotListResult,
)


@register(scope=Scope.READ)
async def list_snapshots(limit: int = 50) -> SnapshotListResult:
    """
    List stored snapshots, newest first.

    Returns
    -------
    SnapshotListResult
        The snapshot summaries.

    """
    return await invoke("snapshot_list", locals_to_params(locals()), SnapshotListResult)  # type: ignore[return-value]


@register(scope=Scope.READ)
async def diff_snapshots(id: int, other_id: int | None = None) -> SnapshotDiffResult:  # noqa: A002
    """
    Diff one snapshot against another.

    Against ``other_id``, or against now when it is omitted.

    Returns
    -------
    SnapshotDiffResult
        Entity, research and top-produced changes.

    """
    return await invoke("snapshot_diff", locals_to_params(locals()), SnapshotDiffResult)  # type: ignore[return-value]
