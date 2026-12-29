# `server_status` Rules

`Scope: read.` Read server status. No params.

Returns: `tick`, `tick_paused`, `speed`, `connected_players`,
`total_players`, `factorio_version`, `active_mods[]`
(name, version), `save_name`, `difficulty`, `spoil_time_modifier`,
`technology_price_multiplier`, `evolution`.

Tested: tick 91674, speed 1.0, 1 player, mods included
`automatron-mcp`, `base`, `space-age`. Mod list and difficulty
are per-world/per-install — re-check, never hardcode.
