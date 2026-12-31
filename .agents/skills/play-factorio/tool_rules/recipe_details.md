# `recipe_details` Rules

`Scope: read.` One recipe's full data, with per-minute
ingredient and product rates.

Params: `recipe` (required), `force`.

Returns: `name`, `enabled`, `categories`, `energy`,
`main_product` (string), `hidden`, `requester`,
`ingredients[]` / `products[]` with `name`, `type`, `count`
and `per_minute`. Use for rate planning; `game_reference
kind: recipe` gives the same raw data but no per-minute
rates. Tested: `iron-plate` → `main_product: "iron-plate"`,
18.75/min both ways (`60 / 3.2` energy); `wooden-chest` →
wood 240/min, chest 120/min.
