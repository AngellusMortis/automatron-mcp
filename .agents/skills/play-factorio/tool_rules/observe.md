# `observe` Rules

## Bulk clearing (default)

**One** `observe` over the whole target area, not chunk-by-chunk:
`types: ["tree", "simple-entity"]`, `limit: 100`, paginate `offset`
until `total` is exhausted. Dedupe by `(name, x, y)` — border
entities can appear twice when scanning adjacent areas. Never do an
unfiltered scan for clearing: ore `resource` tiles flood the result
(totals in the hundreds) and hide the mineable entities.

If `total` shifts while scanning, restart the scan and use a stable
count. If it keeps changing through more than 2 rescans, proceed
with the best list and rescan once after the work.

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

## Tested notes

- Non-detailed `observe` returns `status: null` for unmarked trees and `status: 68` for
  marked ones, and `unit_number: null`; detailed adds inventories, health,
  `rail_connections` (unmarked containers tested: `status: 4` for crash-site-spaceship,
  `status: 2` for wooden-chest).
- `statuses:` filters by status name (e.g. `"no_power"`, `"marked_for_deconstruction"`),
  not by numeric `status`.
- Use `area` for rectangles, or `position` + `radius` (default 32). Pagination is
  `offset` / `next_offset`; defaults: `limit: 100`, `surface: "nauvis"` — do not
  hardcode a surface; use the world's surface name.
