# `deconstruct_entity` Rules

Mark an entity for deconstruction, then mine it for real.
Use for minable wrecks such as `crash-site-spaceship` carrying the
not-deconstructable flag, where `mine_entity` alone fails.

Params: `name`, `position`, `unit_number`, `surface`,
`count` (default 1), `timeout_seconds` (default 120).

Returns an action ID with `marked_for_deconstruction: true`;
poll `get_action_status` — type is `mine`.

Tested: deconstructed a placed wooden chest; it returned to
inventory as a chest item plus its contents. Always `move_to`
into reach first, sequentially — do not run it in parallel with
`move_to`.
