"""Train write tools."""

from __future__ import annotations

from typing import Any

from automatron_mcp.server import invoke, locals_to_params, server


@server.tool()
async def trains(
    train_id: int | None = None,
    surface: str | None = None,
    *,
    manual_mode: bool | None = None,
    schedule: dict[str, Any] | None = None,
    go_to_station: int | None = None,
) -> str:
    """
    Inspect trains, schedules and carriages; modify one.

    explicit train ID when requested.

    schedule uses Factorio's TrainSchedule structure. Groups
    and interrupts are available through get_schedule() in the
    advanced Lua tool; a basic schedule is a separate interface.

    Returns
    -------
    str
        The tool result as JSON.

    """
    return await invoke("trains", locals_to_params(locals()))
