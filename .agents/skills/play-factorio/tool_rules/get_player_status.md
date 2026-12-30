# `get_player_status` Rules

Read-only: the player character's inventory, position, health,
crafting queue, current action, and `last_action`.

**Scope:** `Scope: player.` — use for inventory/position only.
Trust the `Scope:` line in its description (see `SKILL.md`).

Returns: `unit_number`, `surface`, `position`, `name_tag`,
`color`, `health`, `inventory`, `crafting_queue`,
`action`, `last_action`.

Tested: inventory is an array of `{name, quality, count}`;
no capacity field is returned — do not assume slots × stack
size from this tool. Position is the character's, not the
human player's (`get_world`).
