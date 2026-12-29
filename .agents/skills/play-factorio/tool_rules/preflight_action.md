# `preflight_action` Rules

Preview a place or pickup without moving the character or spending
items. Use before an expensive or uncertain place/pickup.

Params: `kind: "place" | "pickup"`, `item`, `position`,
`name`, `unit_number`, `surface`, `stand_position`, `direction`
(default 0), `count` (default 1), `quality` (default normal),
`inventory`, `underground_type: "input" | "output"`.

Returns: `can_now`, `reason` (e.g. `missing_item`), `checks`
(`idle`, `same_surface`, `reach`, `stock`, `placement`,
`capacity`, `insertable`), `transferable`, `partial`,
`capacity_is_estimate`.

Tested: place wooden-chest with none in inventory →
`can_now: false, reason: missing_item, stock: false`. Pickup
against a named container reported `stock: 0, capacity: 4000,
insertable: true`. A pickup with only `position` (no
`name`/`unit_number`) errored: unit_number or name/position
required — supply `name` + `position`.
