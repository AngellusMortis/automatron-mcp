# `register_region` Rules

`Scope: write.` Register a named region with an area and
production targets.

Params: `name`, `area` (`[x1, y1, x2, y2]`), `surface`,
`targets` (name → amount).

Returns the region record (`name`, `area`, `targets`,
`tick`). Tested: `area: [-32, -32, 32, 32]` with
`targets: {"tree-02-red": 5}` stored both, and
`world_overview` listed it. Targets are kept by
`register_region`/`world_overview` but `region_scan`
returns `targets: {}` — see `region_scan.md`.
