# Bulk `mine_entity` Operations

Use for “clear an area” / “clear a chunk” / “clear debris”. The user
prompt stays natural language (“clear the starting area”); _you_ map
it to types, scans and routes here. Do not make the user specify
chunks, internal names or tools.

**NEVER** mine `resource` ore patches unless explicitly told to.

**Time budget: 5–10 minutes for the whole initial clear.** Spend it
once, up front, on scanning and planning — not on re-scanning,
polling or depositing between batches. Note the floor: mining
(60–66 ticks) + walking is ~1.5–2.1 s/tree sequentially, so a
1,000-tree clear takes ~35 min no matter what. Tool-call overhead
is not the bottleneck once the script below is used.

## Main agent: scan once, plan once

1. Load `mine_times.md` from the workspace directory (scope: Nauvis, mining speed 1.0 —
   see below). Probe **one** example of each distinct mineable name not yet tabulated
   (mine time _and_ yield), then update the table. Never re-probe a tabulated name on
   the same surface.
2. Scan the whole area once: `types: ["tree", "simple-entity"]`,
   `limit: 1000`, paginate `offset` until exhausted. Dedupe by
   `(name, x, y)`. For marked-for-deconstruction tasks add
   `statuses: ["marked_for_deconstruction"]`. Do not do an
   unfiltered scan (ore `resource` tiles flood it).
3. **Prebake before writing the script:**
   - Collision bounds: `list_prototypes` for each distinct target
     name; bake `half[name]` = max(|left_top|, |right_bottom|)
     per axis into the script. Targets are not always trees.
   - `ttm` (mine time) and yield per name, from `mine_times.md`.
   - The explicit target list (name, x, y) — the script does not
     rescan, so an early exit leaves a clean remaining list.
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
the whole batch in one script:

- Inside the script: nearest-neighbour from the player's current
  position (greedy, recomputed from the previous _stand_ — do
  not snake by rows; that wastes travel on wide areas).
- Stand = entity position + **1.2 tiles outside the collision-box
  edge** on the approach side, using the prebaked `half[name]`.
- Mine-only if the previous stand is within `half + 1.9` tiles
  of the next entity's centre (reach 2 from the box edge, minus
  margin); otherwise `move_to` → wait for `succeeded` →
  `mine_entity` with `timeout_seconds: ttm + 30`. Never run
  `move_to` and `mine_entity` in parallel — mine checks reach
  before a parallel move finishes. `wait()` caps at 1000 polls.
- Every **10 mines**, call `get_player_status`. If
  `current + expected yield of the next 10 (from `mine_times.md`)
  > capacity`, exit the script and return the unmined list.
  Main agent deposits, then re-runs the script with only the
  remaining targets.
- Missing target: retry once, then skip. After 3 consecutive
  misses, rescan the current area once and rebuild. After 5,
  exit and report miss positions.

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

Mine times, yields, collision boxes, entity names and spawn
locations are **per-surface / per-planet**. Nauvis rows do not
transfer to Vulcanus, Fulgora, Gleba or Aquilo. On a new surface:
re-probe one example per distinct name and re-scan from scratch.

## After all batches

Rescan **only the entities discovered in the initial search**
(one `observe` per chunk that contained a target, or a targeted
re-`observe` of those positions) — assume the user correctly
marked everything before starting, so no new items were added.
Report marked counts per chunk (all zero) and Crash Site sum.
Then update `mine_times.md` (workspace directory) with any new probed rows.
