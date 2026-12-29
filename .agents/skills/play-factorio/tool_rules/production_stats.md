# `production_stats` Rules

`Scope: read.` Per-surface production/consumption flow counts
for one item.

Params: `item` (required, internal name), `surface` (optional,
defaults to `nauvis`), `force` (optional).

Returns: `item`, `surface`, `produced`, `consumed`, `tick`.

Tested: `iron-plate` on nauvis returned produced 0, consumed 0.
Unknown item errors: `Unknown item name: not-a-real-item`.
Counts are flow since the stats were last read/cleared in-game,
not a lifetime total — do not compare across calls without
noting the tick.
