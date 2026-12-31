# `inspect_pollution` Rules

`Scope: read.` Smoke, spores, polluted chunks and polluters,
worst first.

Params: `position`, `radius` (default 64), `limit`
(default 20), `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `pollution_reaching`,
`smoke`, `spores`, `chunks[]`, `polluters[]` (`name`,
`type`, `emissions_per_second`, `position` + `[gps]`).
Tested radius 64 from spawn: three polluters, all
`emissions_per_second: 0` (empty base).
