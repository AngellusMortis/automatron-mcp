"""Train write tools."""

from __future__ import annotations

from automatron_mcp.registry import Scope, register
from automatron_mcp.server import invoke, locals_to_params
from automatron_mcp.types import TrainSchedule, TrainsResult


@register(scope=Scope.WRITE)
async def trains(
    train_id: int | None = None,
    surface: str | None = None,
    *,
    manual_mode: bool | None = None,
    schedule: TrainSchedule | None = None,
    go_to_station: int | None = None,
) -> TrainsResult:
    """
    Inspect trains, schedules and carriages; modify one.

    explicit train ID when requested.

    schedule uses Factorio's TrainSchedule structure. Groups
    and interrupts are available through get_schedule() in the
    advanced Lua tool; a basic schedule is a separate interface.

    Returns
    -------
    TrainsResult
        The tool result as a model.

    """
    return await invoke("trains", locals_to_params(locals()), TrainsResult)  # type: ignore[return-value]
