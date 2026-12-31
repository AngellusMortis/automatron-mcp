# `production_sample` Rules

`Scope: read.` Sample production/consumption flow for an
item over a window; returns the delta since the last sample,
stored as a baseline.

Params: `item` (required), `surface`, `force`,
`window` (accepted values not yet probed — leave unset
unless you know the format).

Returns: `item`, `surface`, `produced`, `consumed`,
`window_ticks`, `baseline_tick`, `tick`. The first
call sets the baseline (`baseline_tick: null`); later
calls report the delta since it. Prefer this over
`production_stats` when comparing across calls.
Tested: `iron-plate` → `window_ticks: 3600`, produced
and consumed 0 on an empty base.
