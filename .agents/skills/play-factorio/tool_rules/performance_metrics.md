# `performance_metrics` Rules

`Scope: read.` Read UPS, game speed and tick pause state.
No params.

Returns: `ups`, `game_speed`, `tick_paused`, `tick`.

Tested: `ups: 60.0`, `game_speed: 1.0`, `tick_paused: false`.
UPS is a short rolling window and is `nil` until two samples
exist — a missing UPS is not an error.
