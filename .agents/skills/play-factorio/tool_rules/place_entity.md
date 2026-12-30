# `place_entity` Rules

Build any `item.place_result` prototype from inventory within
normal reach. No entity whitelist; the engine checks collisions
and placement rules. For complete layouts, tiles, wires and
settings, use native blueprint plans (blueprints are out of
scope for this skill — see `SKILL.md`).

Params: `item`, `position`, `direction` (default 0),
`quality` (default normal), `underground_type` (for underground
belts). **No `surface` parameter** — tested signature only.

Returns: `unit_number`, `name`, `position`, `quality`.
Note the returned position is the entity centre (e.g. placed at
`(45, 40)`, returned `(45.5, 40.5)`).

Tested: placed a wooden chest from inventory after `move_to`
into reach. Always move first, sequentially; check inventory
with `get_player_status` first.
