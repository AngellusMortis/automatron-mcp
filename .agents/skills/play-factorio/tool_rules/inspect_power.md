# `inspect_power` Rules

`Scope: read.` Electric networks, worst first: starved
networks first, then lowest accumulator charge. Includes
production/consumption in kW and biggest producers/consumers.

Params: `limit` (default 20), `surface` (default nauvis —
do not hardcode). No `position`/`radius` — it scans the
whole surface.

Shared `inspect_*` envelope: read `networks`, `starved`
(`name`, `type`, `position` + `[gps]`, `status`),
`total_produced_kw`, `total_consumed_kw`.
`base_power_overview` is an alias returning the same
networks. Tested on an empty base: `networks: []`,
`starved` listed the two characters and the spaceship as
`low_power`, kW totals 0.
