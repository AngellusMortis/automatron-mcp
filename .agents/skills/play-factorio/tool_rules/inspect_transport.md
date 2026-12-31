# `inspect_transport` Rules

`Scope: read.` Belts, inserters and pipes, stuck inserters
first.

Params: `position`, `radius` (default 64), `limit`
(default 20), `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `stuck`, `inserters`,
`belts`, `fluids`. Tested radius 64 from spawn: all
empty on an empty base.
