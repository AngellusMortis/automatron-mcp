# Issues

## Wrong Results

### `logistic_networks` misses items outside a network's top list

`item_across` (`mod/src/lib/diagnostics.lua:356-363`) searches each
network's `top_contents`, which is already cut to `limit` (20 by
default). An item the network holds in a smaller quantity is
reported as absent: with 25 item types in one network, the least
common one (25 in stock) returns an empty `item_across`.

### `inspect_defenses` ranks only the first 500 defenses

`mod/src/lib/diagnostics.lua:285-287` fetches at most 500 entities
in engine order and ranks severity among those, so walls can use up
the budget. With 625 walls and two empty gun turrets in range,
`counts` shows both turrets and `defenses` lists one.
