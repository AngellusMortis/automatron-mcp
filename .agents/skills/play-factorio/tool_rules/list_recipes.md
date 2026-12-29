# `list_recipes` Rules

Read real recipe ingredients, products, category, energy and
research availability. Use before `craft` to know what a recipe
costs, or before planning production.

Params: `query` (substring, internal name), `include_locked`
(default false), `limit` (default 50), `offset` (default 0).

Returns `recipes[]` with `enabled`, `categories`, `energy`,
`ingredients`, `products`, plus `total` / `next_offset`.

Tested: `iron-plate` → 1 iron-ore, energy 3.2, smelting,
enabled. Per-world: recipes, energy and availability vary with
game version and mods. Never hardcode a recipe's ingredients.
