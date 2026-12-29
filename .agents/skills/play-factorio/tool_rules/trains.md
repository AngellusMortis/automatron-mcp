# `trains` Rules

Inspect trains, schedules and carriages; modify one by explicit
train ID. Groups and interrupts are available through
`get_schedule()` in the advanced Lua tool (not an MCP wrapper
here — do not assume it).

Params: `train_id`, `surface`, `manual_mode`, `go_to_station`,
`schedule` (Factorio TrainSchedule: `current`, `records[]`
with `station`, `rail`, `rail_direction`, `wait_conditions`,
`allows_unloading`, `temporary`, `created_by_interrupt`).

Returns: `trains[]`.

Tested: empty world returned `trams: []`. Always pass
`train_id` when modifying; a bare call only lists.
