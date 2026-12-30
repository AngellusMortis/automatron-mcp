"""Snapshot tools: capture, list and diff world state."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import (
    SnapshotDiffResult,
    SnapshotListResult,
    SnapshotResult,
)


@register(scope=Scope.READ)
async def create_snapshot(label: str) -> SnapshotResult:
    """
    Store a labelled snapshot of the world.

    Tick, server config, entities, researched technologies and
    production. Kept in the mod's storage, capped at 50 manual
    snapshots.

    Returns
    -------
    SnapshotResult
        The stored snapshot.

    """
    return await invoke("snapshot_create", locals_to_params(locals()), SnapshotResult)  # type: ignore[return-value]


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
