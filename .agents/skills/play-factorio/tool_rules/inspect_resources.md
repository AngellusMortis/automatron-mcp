# `inspect_resources` Rules

`Scope: read.` Resource patches, largest first.

Params: `position`, `radius` (default 64), `limit`
(default 20), `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `patches[]` (`name`,
`amount`, `position` + `[gps]`, `fluid`, `tiles`).
`base_resources_overview` is an alias returning the same
patches. Tested: radius 200 from spawn listed stone patches
(`amount: 4665` at `[gps=81.50, -151.50]`) largest first.
