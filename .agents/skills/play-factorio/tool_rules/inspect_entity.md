# `inspect_entity` Rules

Inspect one entity: inventories (index + aliases + slots +
contents), connected rails, health, status, recipe, fluids,
energy. No reach required.

Params: `name` + `position`, **or** `unit_number`; `surface`
(default nauvis — do not hardcode; use the world's surface).

**Position alone errors** (`unit_number or name/position is
required`). Always supply `name` + `position` or
`unit_number`.

Tested: both forms returned identical records for the spaceship
(inventory `index: 1`, aliases including `chest`).
