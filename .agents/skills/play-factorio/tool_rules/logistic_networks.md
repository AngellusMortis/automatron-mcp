# `logistic_networks` Rules

`Scope: read.` Roboport networks: robots, charging queues
and biggest stocks.

Params: `item` (optional — filter by stock item), `limit`
(default 20), `surface` (default nauvis — do not hardcode).

Shared `inspect_*` envelope: read `networks` and, when
`item` is set, `item` / `item_across`. Tested with
`item: "iron-plate"` on an empty base: `networks: []`.
