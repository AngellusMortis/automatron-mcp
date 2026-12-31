# `list_trains` Rules

`Scope: read.` List trains, problem trains first: no path,
destination full, no schedule, long waits.

Params: `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `trains[]`. Use for
listing; use `trains` (`tool_rules/trains.md`) to modify
one by explicit `train_id`. Tested on an empty world:
`trains: []`.
