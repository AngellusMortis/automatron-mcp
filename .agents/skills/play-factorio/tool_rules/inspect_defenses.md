# `inspect_defenses` Rules

`Scope: read.` Turrets, walls, gates, mines and radars,
worst problems first.

Params: `position`, `radius` (default 64), `limit`
(default 20), `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `defenses[]`.
`base_defenses_overview` is an alias returning the same
defenses. Tested radius 64 from spawn: `defenses: []` on
an empty base.
