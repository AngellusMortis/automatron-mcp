# Issues

## Hangs

### The 51st blueprint job hangs the server

`next_id` in `mod/src/lib/jobs.lua:16-21` evicts with
`while #jobs >= MAX_JOBS do jobs[1] = nil end`. Jobs are keyed by an
ever-increasing counter, so clearing key 1 leaves `#jobs` at 50 and
the loop never ends. After 50 jobs, the next `make_blueprint`,
`prepare_blueprint` or `deploy_ghosts` call never returns: the
server sits at 100% CPU and stops answering RCON until it is killed.

Reproduced on Factorio 2.1.28 by calling `make_blueprint` 51 times.
Fix: `plans/performance.md` step 1.

### A game that stops answering leaves tool calls pending forever

`Bridge.command` (`mcp/src/automatron_mcp/bridge.py:93-122`) applies
`TIMEOUT` to the connect only. Once a command is sent it waits for
the response with no time limit while holding the bridge lock, so
every later tool call and the heartbeat queue behind it. The client
gets neither a result nor an error, and because the heartbeat never
fails, the game tools stay listed.

With the server hung by
[the 51st blueprint job](#the-51st-blueprint-job-hangs-the-server),
`make_blueprint` and a following `automatron_ping` are both still
pending after 40 s, while `tools/list` answers in 51 ms.

## Wrong Results

### `inspect_power` counts every entity as starved

`electric_networks` and `inspect_power`
(`mod/src/lib/diagnostics.lua:110-180`) filter on
`electric_network_id` and `status`, which are not entity search
filter keys. The engine ignores them. Each network's
`starved.no_power` and `starved.low_power` are the entity count of
the whole surface (54,100 and 54,100 on a 54,100-entity surface),
`accumulator_count` and `accumulator_charge` cover every accumulator
on the surface for each network, and the `starved` list holds the
first entities of any kind (a transport belt reported as
`low_power`).

`base_power_overview` and `inspect_area` return the same numbers.
Fix: `plans/performance.md` step 4.

### `attention` reports no machines once its scan cap is reached

`scan` in `mod/src/tools/read/attention.lua:158-236` fetches every
entity the force owns and stops reading at `scan_cap` (2,500 by
default). The cap is spent on whatever the engine returns first: on
a 54,100-entity surface that includes 2,500 unpowered assembling
machines it returns `machines_total = 0` and `attention_total = 0`
with `capped = true`. `conversation_claim` carries the same scan as
its base summary (`mod/src/lib/conversation.lua:196`).

The ghost search at `:290` has the same shape (read from the code,
not reproduced): tile ghosts count against its `limit = 10` and only
entity ghosts can be reported as buildable.

Fix: `plans/performance.md` step 5.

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
