# `list_recipes` Rules — superseded

Use `game_reference` with `kind: "recipe"` for one
recipe's ingredients/products/energy/categories, and
`find_recipes` to find a recipe by product, ingredient
or category. `recipe_details` adds per-minute rates
(once its bug is fixed).

This tool returns `recipes[]` with `enabled`,
`categories`, `energy`, `ingredients`, `products`,
plus `total` / `next_offset`. Kept only so old notes
still resolve.
