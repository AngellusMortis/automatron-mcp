# `belt_route` Rules

`Scope: read.` A straight-line belt route between two
positions, read-only.

Params: `from_position`, `to_position` (required),
`surface`.

Returns: `length`, `segments[]` (one position per tile),
`gaps[]` (`position`, `size`, `type` — e.g.
`underground-belt` for long runs). Tested (0,0)→(10,0):
10 segments, one underground-belt gap of size 10 at (5, 0).
It does not check obstacles — plan the route, then place.
