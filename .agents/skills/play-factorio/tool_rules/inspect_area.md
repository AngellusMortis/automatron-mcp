# `inspect_area` Rules

`Scope: read.` Diagnose an area: problem entities plus
power, worst first.

Params: `position`, `radius` (default 64), `limit`
(default 20), `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `problems[]` (`name`,
`type`, `unit_number`, `position` + `[gps]`, `status`)
and `power` (`networks`, `starved`, kW totals). Tested:
radius 400 from spawn reported the crash-site-spaceship
(`status: 4`) and three `low_power` entities in `power.starved`.
Prefer the narrower `inspect_power` / `inspect_threats` /
`inspect_resources` when you only need one facet.
