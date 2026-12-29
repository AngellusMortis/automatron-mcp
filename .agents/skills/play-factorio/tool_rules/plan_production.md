# `plan_production` Rules

`Scope: read.` Plan production of an item at a rate, read-only.
Builds nothing.

Params: `item` (required, internal name), `rate` (optional,
default 10, per minute), `force` (optional).

Returns: `item`, `rate`, `tree` (recursive: item, rate,
recipe, category, per_craft, machines {name, per_minute, count,
alternatives}, ingredients, blockers, warnings), `research`,
`blockers`, `warnings`, `feasible`.

Tested: `iron-plate` at 10/min → feasible, stone-furnace
count 1, ingredient iron-ore from resource. Unknown item does
not error: `feasible: false` with a `NO_RECIPE` blocker.
Use it to size a build before placing anything.
