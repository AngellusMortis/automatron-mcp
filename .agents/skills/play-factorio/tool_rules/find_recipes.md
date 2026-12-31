# `find_recipes` Rules

`Scope: read.` Find recipes by name, product or ingredient,
optionally by category. Reverse lookup: `game_reference`
matches only the recipe's own internal name.

Params: `query` (substring), `category`, `force`,
`include_locked` (default false), `limit` (default 50),
`offset`.

Returns `recipes[]` with `name`, `enabled`, `categories`,
`energy`, `ingredients`, `products`, plus `total` /
`next_offset`.

Tested: `query: "iron-plate"` returned recipes _using_
iron-plate (burner-inserter, …), not the iron-plate recipe;
`category: "smelting"` returned copper-plate, iron-plate.
Use before `craft` when you know an ingredient/product but
not the recipe name. Per-world: recipes vary with version and
mods. Never hardcode ingredients.
