# `attention` Rules

Compact perception. Use first when starting a task, after a failure,
or when the base state is unknown — before a full `observe` scan.

Params: `surface`, `force`, `position`, `radius`, `limit` (default 20),
`scan_cap` (default 2500), `initiative` (default false).

Returns: `machines_total`, `summary` by type/status, nearest-first
`attention` list, power grid health, research state, `phase`,
ghost/deconstruction counts. With `initiative: true` also
queueable research, lab count, buildable ghosts.

Tested: on an empty base returned `machines_total: 0`,
`attention: []`, `has_grid: false`, `research: {current: null,
queued: 0}` — `initiative` added no fields when nothing was
queueable. Do not treat an empty result as proof a base is clear;
use `observe` for entities.

Per-world: results depend on mods/version. Do not hardcode counts.
