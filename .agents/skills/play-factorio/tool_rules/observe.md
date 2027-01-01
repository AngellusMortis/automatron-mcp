# `observe` Rules

## Bulk clearing (default)

**One** `observe` over the whole target area, not chunk-by-chunk:
`types: ["tree", "simple-entity"]`, `compact: true`, `limit: 100`,
paginate `offset` until `total` is exhausted. Dedupe by `(name, x, y)` — border
entities can appear twice when scanning adjacent areas. Then
**exclude every Never-Mine entity** (`tool_rules/mine_entity.md`:
crash-site wrecks, `resource`, `corpse`, `simple-entity-with-owner`,
`fish`) before planning — always, at scan time. Never do an
unfiltered scan for clearing: ore `resource` tiles flood the result
(totals in the hundreds) and hide the mineable entities.

If `total` shifts while scanning, restart the scan and use a stable
count. If it keeps changing through more than 2 rescans, proceed
with the best list and rescan once after the work.

## Compact scans (`compact: true`)

For large-scale scans where only _where_ things are matters, use
`compact: true` (default `false`). The result has `groups` instead of
`entities`: one entry per prototype `name`, with `positions` as
`[x, y]` pairs and `unit_numbers` parallel to `positions` — present
only when every entry in the group has one. It leaves out `force`,
`direction`, `quality`, `status` and all detailed data. Pagination
slices by entity, not by group, so a group on a page boundary can be
split across pages; paginate `offset` / `next_offset` until `total`
is exhausted. Call again without `compact` to drill into a position
for `status`, `direction`, `quality` or detailed data. Do not use
`compact` for containers you need the contents of — that needs
`detailed: true` (see Containers).

## Sort order (engine order — do not assume)

Entities are in **engine order**: the engine's spatial-index walk,
which is stable for a given set of entities but is neither distance
from the search position nor creation order, and is not documented
by the API. It is **not** `y`, then `x`, then `unit_number` — do not
sort by hand on an assumption, do not take the first entity as the
nearest, and do not treat order as meaningful. Pages follow the
same engine order, so `offset` / `next_offset` paging covers the
whole result without overlap — just collect every page.

## Single-chunk scans

Only when a task or a miss-rescan needs one chunk: scan a single
32×32 chunk with `types: ["tree", "simple-entity"]`, paginated as
above.

## Containers

For lootable containers, use one `observe` over the area with
`types: ["container"], detailed: true` — find every source and its
contents at once.

## Marked for deconstruction

Use `statuses: ["marked_for_deconstruction"]` — do not scan
unfiltered and filter `status: 68` by hand. No `detailed: true`
needed. Tested northeast of spawn: the filter returned only
the 69 marked trees (all `status: 68`); an unfiltered scan of
the same area returned 109 entities, unmarked ones with
`status: null`. `inspect_entity` still shows `status: 68` on a
marked entity. Unknown status names error ("Unknown entity
status") — the only tested name is `marked_for_deconstruction`.

**NEVER** fall back to a radius guess without asking first.

## Verification (never scan the whole area unfiltered)

After a clear, verify with **filtered scans only** — two calls,
not one unfiltered pull of everything:

1. `statuses: ["marked_for_deconstruction"]` over the target
   area — must return 0 entities **excluding Never-Mine
   entities** (marked `fish` left in place is expected, not a
   failure).
2. `names:` listing the crash-site names (`crash-site-spaceship`,
   `-wreck-big-{1,2}`, `-wreck-medium-{1,2,3}`, `-wreck-small-{1,2,3,4,5,6}`)
   over the target area — count by name and sum (~12 entities
   returned, not thousands).

An unfiltered `limit: 100` paginated scan of a 256×256 area
returns ~3,453 entities across ~35 pages and re-scans the whole
area server-side per page — a lag spike, and client-side
filtering after the fact (`status === 2` is **not** marked;
marked is `status: 68` via the `statuses` filter).

## Tested notes

- Non-detailed `observe` returns `status: null` for unmarked trees and `status: 68` for
  marked ones, and `unit_number: null`; detailed adds inventories, health,
  `rail_connections` (unmarked containers tested: `status: 4` for crash-site-spaceship,
  `status: 2` for wooden-chest).
- `statuses:` filters by status name (e.g. `"no_power"`, `"marked_for_deconstruction"`),
  not by numeric `status`.
- `observe` records omit per-entity `surface` (the result's top-level
  `surface` is the surface), `quality` when it is `normal`, and
  `direction` when it is 0 (north). Absent means the default — do not
  treat it as unknown. `inspect_entity` still returns all three
  explicitly.
- Use `area` for rectangles, or `position` + `radius` (default 32). Pagination is
  `offset` / `next_offset`; defaults: `limit: 100`, `surface: "nauvis"` — do not
  hardcode a surface; use the world's surface name.

## Prefer the inspect_* tools for their own job

For nests/worms use `inspect_threats` (nearest-first, `[gps]`); for ore patches use
`inspect_resources` (largest-first). `observe` is for entities you need to act on
(mine/loot) — the inspect tools only report.
