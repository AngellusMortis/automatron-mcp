# Bulk `mine_entity` Operations

Use for “clear an area” / “clear a chunk” / “clear debris”. The user
prompt stays natural language (“clear the starting area”); _you_ map
it to types, scans and routes here. Do not make the user specify
chunks, internal names or tools.

**NEVER** mine `resource` ore patches unless explicitly told to.

**Never-Mine exclusion (scan time, always):** filter out every
Never-Mine entity from `tool_rules/mine_entity.md` before planning
— crash-site wrecks, `resource` patches, `corpse` types,
`simple-entity-with-owner` entities and `fish`. Never include them
in a target list, and never count a marked `fish` left in place as
unfinished work at verification. Only the user removes them.

**Time budget: 15 minutes or less for the whole initial clear**
(startup ≤ 2 min, setup ≤ 1 min, mining ≤ 10 min, verification
≤ 1 min). Spend it once, up front, on scanning and planning — not
on re-scanning, polling or depositing between batches. Note the
floor: mining (60–66 ticks) + walking is ~1.5–2.1 s/tree
sequentially, so a 1,000-tree clear takes ~35 min no matter what.
Tool-call overhead is the bottleneck once the script below is used
— polling, not mining, cost 44 min for 420 entities.

## Main agent: scan once, plan once

1. **Prebake from `game_reference`** (one call per distinct
   target name, `kind: "entity"`): `collision_box` → bake the
   **per-axis absolute box** (`position + collision_box`, left
   and right separately — never `max(|left_top|, |right_bottom|)`,
   boxes are asymmetric) and its **expanded box** (0.6 tiles
   on every side); `mine_time` (seconds) and `minable_results`
   (yield). Do not probe mine times or yields per name.
2. **Derive `ttm` from the wiki formula** (no probing):
   production rate = `(1 + mining_speed_modifier) * .5 /
   mine_time` (resource/sec), so `ttm = 60 / production rate`,
   with `mining_speed_modifier` from `get_player_status`.
   Allow +1 tick (measured 241 vs 240 for `big-rock`); it is
   irrelevant next to `timeout_seconds: ttm + 30`.
3. Scan the whole area once with a **server-side filter**:
   `statuses: ["marked_for_deconstruction"]` for marked tasks,
   `types: ["tree", "simple-entity"]` otherwise, `limit: 100`,
   paginate `offset` until exhausted. Dedupe by `(name, x, y)`, then
   **exclude every Never-Mine entity** (see above) before planning.
   **Never** scan the whole area unfiltered and filter by hand:
   the server serializes every entity (ore `resource` tiles flood
   it, thousands of entities) on every page, and client-side
   filtering after the fact is both slow and a lag spike. The
   prompt's "Marked for Deconstruction" call-out exists precisely
   so the `statuses` filter does the work server-side.
   **Cluster-first planning.** Group targets into clusters:
   entities within ~10 tiles of each other (single-linkage on
   centre distance). Order clusters by distance from the player's
   start position, and inside a cluster sweep north-to-south
   (decreasing `y` first is wrong — sweep in the direction that
   keeps the next target nearest the previous stand; do not snake
   by rows across the whole area). Mine each cluster completely
   before moving to the next: nearest-neighbour from the previous
   stand, but never skip a neighbour to jump to a far cluster and
   come back. Store the remaining list after **every** successful
   mine, not at batch end — a lost batch costs a full rescan.
4. **Inventory capacity — measure at the start of the task.**
   Capacity grows with research, but is unlikely to change mid-task.
   Measure it once at task start (mine until the inventory stops
   growing, record total item count), store it with the research
   state, and reuse it for the task. Re-measure at the start of
   the next task if research has changed since, or if a mine
   fails to increase the count earlier than expected.

## Mining: one `codemode` script, not a subagent

A subagent costs ~5 model requests per entity (move → poll →
mine → poll) — 28 trees took 7 minutes. A `codemode` script is
**one** model request regardless of internal tool calls, so do
the batch in one script, in **batches of ≤ 50 entities** — larger
scripts hit interruption ceilings and lose progress. Store the
remaining list after **every** successful mine, not at batch end:
- Fetch `get_player_status` **once per batch**; between entities use
  the last stand as the current position, never a per-entity
  `get_player_status` call.

- Inside the script: nearest-neighbour from the player's current
  position, recomputed from the previous _stand_.
- **Stand on the near side only, just inside reach:** **0.6
  tiles outside the collision-box edge** on the side facing the
  player, using the prebaked per-axis box. Reach is 2 tiles
  from the box edge, so 0.6 is plenty — never drive to the far
  side, and never stand 1.2+ tiles out: both make the pathfinder
  drive through the entity's own collision box and stall.
  Approach in a **single stage by default**: move straight to
  the stand, perpendicular to the edge. Use **two stages** only
  for rocks, crash-site boxes, far-side stands, or a leg through
  a gap under 1.0 tile between expanded boxes — first a clearing
  point at least 2 tiles past the stand, then the stand. Never
  approach a south stand from the north. Validate the whole leg
  against every expanded box, not just the stand tile (see
  `tool_rules/move_to.md`).
- Mine-only if the previous stand is within **1.9 tiles of the
  next entity's box edge** and not inside the box (reach 2 from
  the box edge, minus margin); otherwise `move_to` → wait for
  `succeeded` → `mine_entity` with `timeout_seconds: ttm + 30`.
  Never run `move_to` and `mine_entity` in parallel — mine checks
  reach before a parallel move finishes, and actions do not
  queue: a `move_to` after a `mine_entity` fails until the mine
  is `succeeded`. Wait with the standard `go()` helper from
  `tool_rules/move_to.md`: poll up to 20 times for a move and 12
  for a mine, return only on `succeeded`, `cancel_action` after
  3 polls with no `last_progress_tick` change.
- **Stall detector, baked in:** if `progress.last_progress_tick`
  has not changed after 3 polls of `get_action_status`,
  `cancel_action` and try the next side immediately — do not
  wait out the move timeout. A waypoint inside a neighbour's
  collision box (e.g. the 0.19-tile gap between two wrecks)
  stalls forever; retrying the same side wastes minutes.
- **Deposit on demand, not on a schedule:** every 10 mines,
  call `get_player_status`. Deposit only if `current + expected
  yield of the next 10 (from `minable_results`)` > capacity.
  Otherwise keep carrying across batches. Do not deposit after
  exactly N trees — travel to storage dominates.
- **Error correction, baked in:** wrap each mine in `try/catch`.
  On a miss, re-`observe` that single entity once: if gone, drop
  it from the list and continue; if present, retry once from the
  other side. After 3 consecutive misses, rescan the current
  area once and rebuild. After 5, exit and report miss positions.
  Do not over-correct: one single-entity re-observe per miss,
  one area rescan per 3 misses — full-area rescans eat the
  time budget.

Tested: 60 trees in 126.8 s, 0 misses.

## Deposit rule (travel dominates)

Do **not** deposit per chunk or per batch by default. Carry
across batches. Deposit only when the script exits on the
inventory check above, when you pass within reach of a storage
chest on the way to the next batch, or at the end of the whole
task. When depositing, one `get_player_status` then one transfer
per item type. **Chest selection: match by contents first** —
one `observe` (`types: ["container"], detailed: true`) over the
storage area, put each type in a chest already containing it
(wood → wood chest, stone → stone chest); if no chest matches,
use the first chest.

## Scope warning

Entity names, `mine_time`, yields and collision boxes are
per-mod-set (`game_reference` is cached per mod set). The
mine-time _factor_ is per-surface/research state: re-calibrate
on a new surface or after mining-speed research. Nauvis rows
do not transfer to Vulcanus, Fulgora, Gleba or Aquilo.

## After all batches

Verify with **filtered scans only** — never an unfiltered scan
of the whole area (see step 3):

1. `observe` with `statuses: ["marked_for_deconstruction"]`
   over the target area — must return 0 entities **excluding
   Never-Mine entities** (marked `fish` left in place is expected
   and is not a failure).
2. `observe` with `names:` listing the crash-site names
   (`crash-site-spaceship`, `crash-site-spaceship-wreck-big-{1,2}`,
   `-medium-{1,2,3}`, `-small-{1,2,3,4,5,6}`) over the target
   area — count by name and sum. This returns only the wrecks
   (~12 entities), not the whole area.

Report marked count (zero) and the Crash Site sum. Then
re-derive `ttm` from the wiki formula if the
`mining_speed_modifier` changed.
