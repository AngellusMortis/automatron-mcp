# `regional_route` Rules

`Scope: read.` Route between two points: distance and
exit direction.

Params: `route_start`, `route_end` (required),
`exit_direction` (default 4).

Returns `start`, `end`, `distance` (Euclidean), and
`exit_direction` — an input echo, **not** derived from
the route: east, west, north and south routes all
returned the default `4` unless set. `exit_direction`
uses the Factorio 8-direction enum: 0 = north (decreasing
`y`), 2 = east (increasing `x`), 4 = south (increasing
`y`), 6 = west (decreasing `x`), odd values diagonals.
Set it to the way you want to leave the region. Tested:
(0,0)→(10,0) → `distance: 10.0`; (0,0)→(10,-10) →
`distance: 14.142…`.
