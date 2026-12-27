"""Player item transfer tools."""

from __future__ import annotations

from typing import Literal

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def transfer_items(
    item: str,
    count: int,
    direction: Literal["to_entity", "from_entity"],
    unit_number: int | None = None,
    name: str | None = None,
    position: dict[str, float] | None = None,
    surface: str | None = None,
    inventory: str | int | None = None,
    quality: str = "normal",
) -> str:
    """
    Transfer real items to/from a nearby entity.

    Discover inventory indices with inspect_entity. inventory
    accepts a numeric index or a defines.inventory name. No
    per-entity role whitelist.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("transfer_items", locals_to_params(locals()))
