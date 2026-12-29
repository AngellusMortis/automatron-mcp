# `entity_metrics` Rules

`Scope: read.` Per-surface entity census: total, top types
and top forces. No params.

Returns: `surfaces[]` (`name`, `total`, `top_types[]`
(`name`, `count`), `top_forces[]` (`name`, `count`)).

Tested: `nauvis` total 59826, top types included trees and
biters. Counts are a snapshot of loaded/generated chunks only —
not a whole-map census. Use `observe` for a specific area.
