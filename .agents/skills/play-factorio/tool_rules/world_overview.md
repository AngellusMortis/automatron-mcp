# `world_overview` Rules

`Scope: read.` List registered regions and the event
counter.

Params: none.

Returns: `regions[]` (registered regions with their
`targets` preserved), `tick`, `event_count`, `events`.
Tested: after registering regions, `regions` listed them
all; `event_count` stayed 0 until something recorded an
event (see `events_since.md`).
