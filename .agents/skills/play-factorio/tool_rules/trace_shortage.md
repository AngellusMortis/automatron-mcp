# `trace_shortage` Rules

`Scope: read.` Trace a shortage in a region: clues from
the recipe's state.

Params: `recipe`, `region` (registered region name).

Returns `clues[]` — e.g. `["check supply of iron-ore"]`
for `iron-plate`, `["check supply of copper-ore"]` for
`copper-plate`. Tested on empty regions: the clue is the
recipe's ingredient supply, so it is only as useful as
the region's actual production.
