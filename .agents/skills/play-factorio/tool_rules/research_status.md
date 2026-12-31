# `research_status` Rules

`Scope: read.` What is being researched, the queue, and
what can be researched now.

Params: `force`, `technology` (one technology to inspect).

Returns: `current`, `progress`, `queue`, `available`,
and, with `technology`, that technology's `researched`,
`enabled`, `cost`, `prerequisites`, `unlocks`,
`unmet`. Use for reading research; use `research` to
queue. Tested: empty world → `current: null`, `queue: []`;
`mining-productivity-1` → `unmet: ["advanced-circuit"]`.
Do not hardcode `available` — it changes with research.
