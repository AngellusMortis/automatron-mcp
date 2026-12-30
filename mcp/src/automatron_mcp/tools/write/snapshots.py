"""Snapshot write tools: capture world state."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import SnapshotResult


@register(scope=Scope.WRITE)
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
