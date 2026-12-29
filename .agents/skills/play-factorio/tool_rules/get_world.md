# `get_world` Rules

Read-only world inventory. Use at task start to learn surfaces,
sandbox surfaces, connected players, forces, and game speed.

Params: none.

Returns: `surfaces[]` (name, index, platform, sandbox), `players[]`
(name, index, connected, surface, position), `forces`, `game_speed`,
`tick`.

Tested: one surface (`nauvis`), one connected human player, forces
`player`/`enemy`/`neutral`, `game_speed: 1.0`. Note: the human
player's position moves independently of the player character
controlled by `move_to` — do not use `players[]` position as the
character's position. Per-world: surfaces/forces vary with mods.
