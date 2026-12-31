# `events_since` Rules

`Scope: read.` List recorded events with an id greater
than `after`.

Params: `after` (default 0).

Returns: `regions`, `tick`, `event_count`, `events`.
Tested: `after: 0` on a fresh world returned
`event_count: 0`, `events: []` — registering a region
did not record an event. What generates events is not
yet known; fill this in during a playthrough.
