# `get_player_status` Rules

Read-only: the player character's inventory, position, health,
crafting queue, current action, and `last_action`.

Fetch **once per batch**, not per entity: between entities use
the last stand as the current position (see
`task_optimizations/bulk_mine.md`).

**Scope:** `Scope: player.` — use for inventory/position only.
Trust the `Scope:` line in its description (see `SKILL.md`).

Returns: `unit_number`, `surface`, `position`, `name_tag`,
`color`, `health`, `inventory`, `crafting_queue`,
`action`, `last_action`.

Tested: inventory is an array of `{name, quality, count}`;
no capacity field is returned — do not assume slots × stack
size from this tool. Position is the character's, not the
human player's (`get_world`).

**Attributes:** `attributes` holds modifiers and bonuses:
`crafting_speed`, `mining_speed_modifier`,
`running_speed_modifier`, `health_bonus`, reach/build/
pickup/drop bonuses, `inventory_slots_bonus`,
`trash_slot_count` — all `0.0` on an unresearched character.
**Mining speed:** wiki formula: `(1 + Mining Speed
Modifier) * .5 / Mining time = Production rate
(resource/sec)` — `mining_speed_modifier` is an additive
bonus relative to 1, base speed 0.5. Use it for mine-time
estimates (see `task_optimizations/bulk_mine.md`); there is no separate
absolute `mining_speed` field, and no inventory capacity
field.
