# Issues

## Wrong Results

### Snapshots never record researched technologies

`capture` in `mod/src/lib/snapshots.lua:101-105` reads
`game.forces.player.researches`, which `LuaForce` does not have. The
error is swallowed, so `researched` is always empty: a snapshot
taken with one technology researched holds 0 entries. Fix:
`plans/performance.md` step 8.

### `snapshot_diff` stores a snapshot on every call without `other_id`

`mod/src/tools/read/snapshots.lua:31` captures the comparison point
with `snapshots.capture(s, "auto", "auto")`, which stores it. A read
tool therefore changes the save, and once the 200-entry auto bucket
is full each call pushes one hourly snapshot out of it. Two calls
take `snapshot_list` from 1 entry to 3. Fix: `plans/performance.md`
step 8.

### `entity_metrics` reports 0 entities for every force

`get_entity_metrics` (`mod/src/lib/metrics.lua:135-161`) counts
`top_forces` with `count_entities_filtered({name = <force name>})`,
which matches entity prototypes named like the force. The filter
needs `force =`. On a surface with 54,300 player entities it returns
`{"name": "player", "count": 0}`.

### `entity_metrics` ranks entity types from a 500-entity sample

`get_entity_metrics` (`mod/src/lib/metrics.lua:138`) picks
`top_types` from `find_entities_filtered({limit = 500})`, the first
500 entities in engine order, and counts only the names it finds
there. On a surface with 40,000 belts, 10,000 walls and 2,500
assembling machines it lists `transport-belt` alone.

### `get_memory_metrics` never reports `loaded_chunks`

`mod/src/lib/metrics.lua:97` reads `#surface.chunks`, and
`LuaSurface` has no `chunks` key. The error is swallowed, so the
field is missing for every surface. `surface.get_chunks()` is the
iterator that exists; counting through it costs about 4 µs per chunk
(4.9 ms for 1,225 chunks).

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
