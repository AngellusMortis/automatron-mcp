# `recipe_machines` Rules

`Scope: read.` List the machines that can run a recipe,
slowest first.

Params: `recipe` (required, internal name), `force`.

Returns: `recipe`, `category`, `machines[]` with `name`,
`crafting_speed`, `module_slots`, `researched`, `category`.

Tested: `iron-plate` → stone-furnace (1.0, researched),
steel-furnace (2.0), electric-furnace (2.0). Use to pick a
machine before placing one; `game_reference` gives each
machine's speed individually but not the recipe→machine
mapping.
