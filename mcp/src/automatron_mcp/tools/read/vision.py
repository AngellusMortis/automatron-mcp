"""Text-map vision: a bounded glyph grid around a position."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import VisionResult


@register(scope=Scope.READ)
async def vision(
    x: float = 0,
    y: float = 0,
    size: int | None = None,
    surface: str | None = None,
    force: str | None = None,
) -> VisionResult:
    """
    Read a text map of tiles around a position.

    One glyph per tile: ``?`` uncharted chunk, ``w`` water, ``i``
    inserter, ``c`` chest, ``r`` rail, ``S`` signal, ``B`` belt,
    ``M`` assembling machine, ``D`` mining drill or furnace, ``T``
    tree, ``E`` enemy, ``G`` ghost, ``.`` empty land. Rows are
    north-to-south strings. The default size is 48 tiles, clamped
    to 96; the agent zooms in, it does not dump the whole map.

    Returns
    -------
    VisionResult
        The grid, its size and its center.

    """
    return await invoke("vision", locals_to_params(locals()), VisionResult)  # type: ignore[return-value]
