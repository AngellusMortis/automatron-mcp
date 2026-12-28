"""Player mining and deconstruction interaction tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import DeconstructEntityResult, MineEntityResult, Position


@register(scope=Scope.PLAYER)
async def mine_entity(
    unit_number: int | None = None,
    name: str | None = None,
    position: Position | None = None,
    surface: str | None = None,
    count: int = 1,
    timeout_seconds: float = 120,
) -> MineEntityResult:
    """
    Mine resources or recover structures using real mining.

    time and interaction reach.

    Returns
    -------
    MineEntityResult
        The tool result as a model.

    """
    timeout = timeout_seconds
    return await invoke("mine_entity", locals_to_params(locals()), MineEntityResult)  # type: ignore[return-value]


@register(scope=Scope.PLAYER)
async def deconstruct_entity(
    unit_number: int | None = None,
    name: str | None = None,
    position: Position | None = None,
    surface: str | None = None,
    count: int = 1,
    timeout_seconds: float = 120,
) -> DeconstructEntityResult:
    """
    Mark an entity for deconstruction, then mine it for real.

    Works on minable wrecks such as crash-site-spaceship that carry the
    not-deconstructable flag.

    Returns
    -------
    DeconstructEntityResult
        The tool result as a model.

    """
    timeout = timeout_seconds
    return await invoke(
        "deconstruct_entity", locals_to_params(locals()), DeconstructEntityResult
    )  # type: ignore[return-value]
