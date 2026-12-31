# `craft` Rules

Queue hand crafting using real ingredients and game time.
Returns an action ID; poll `get_action_status`.

Params: `recipe`, `count` (default 1), `quality`.

Tested: `wooden-chest` (8 wood) → 1 chest in 31 ticks.
`stone-brick` with no stone errored: "Missing crafting
ingredients". Check ingredients with `game_reference`
(`kind: "recipe"`) or `find_recipes` and inventory
with `get_player_status` first.
