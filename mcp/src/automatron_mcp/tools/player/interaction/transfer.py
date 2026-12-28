"""Player item transfer tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import Position, TransferItemsResult


@register(scope=Scope.PLAYER)
async def transfer_items(
    item: str,
    count: int,
    direction: Literal["to_entity", "from_entity"],
    unit_number: int | None = None,
    name: str | None = None,
    position: Position | None = None,
    surface: str | None = None,
    inventory: str | int | None = None,
    quality: str = "normal",
) -> TransferItemsResult:
    """
    Transfer real items to/from a nearby entity.

    Discover inventory indices with inspect_entity. inventory
    accepts a numeric index or a defines.inventory name. No
    per-entity role whitelist.

    Returns
    -------
    TransferItemsResult
        The tool result as a model.

    """
    return await invoke(
        "transfer_items", locals_to_params(locals()), TransferItemsResult
    )  # type: ignore[return-value]
