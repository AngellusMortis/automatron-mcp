# Hard-alert interrupt

Alerts, damage and death set one `interrupt` flag that cancels
the current batch mid-flight, so a biter attack is answered
before the next tool call. Diagnostics report; this preempts.

Source: Second Shift 0.1.7 `game_feed.lua:22-25, 63-132`
(`~/private/automatron-mcp/analysis/second-shift.md`).

## Rules

- One interrupt across simultaneous fronts — never cancel a
  firing sequence (a turret mid-shot, a craft in progress).
- The interrupt must survive a dead batch: if nothing is
  running, the flag stays set until the agent reads it.
- The agent must see it without polling a snapshot: the flag
  rides the existing `take_game_feed` read, not a new push
  channel (see JSONL export, on hold).

## Current state (do not rewrite from scratch)

- `mod/src/lib/jobs.lua` holds blueprint jobs in `storage`;
  there is no generic "current batch" concept yet.
- `mod/src/lib/camera.lua:530` already handles
  `on_entity_died` for the camera.
- No `game_feed` module, no `take_game_feed` operation, and
  no `interrupt` field in any tool result.

## 1. `lib/game_feed.lua` (mod)

- `storage.game_feed = {queue = {}, interrupt = nil, active = {},
  dead = false, respawn = false}`.
- Feed events from `on_entity_died` (biter death, engineer
  death), `on_player_damaged` / `on_entity_damaged` (damage),
  and `p.get_alerts{}` polled every 30 ticks.
- Set `interrupt = true` on any alert/damage/death, unless a
  firing sequence is active (`storage.stop_seq` matches the
  current sequence id — Second Shift's guard).
- Clear `interrupt` only when `active` is empty and not dead
  and not respawning, and after `take_game_feed` drains the
  queue (drain clears `queue`, `interrupt`, `signalled`,
  `respawn` together).

## 2. Cancel the batch

- A batch is a `lib/jobs.lua` job in state `running`. When
  `interrupt` is set, the next `on_tick` marks it `interrupted`
  and stops its next step; the job id stays valid so
  `inspect_job` still reports it.
- No new job kind: `make_blueprint`, `prepare_blueprint` and
  `deploy_ghosts` already go through `jobs.lua`.

## 3. `take_game_feed` operation

New `mod/src/tools/read/game_feed.lua`, returning
`{events = [...], interrupt = bool, combat = bool}` and
draining the queue. Python tool
`mcp/src/automatron_mcp/tools/read/game_feed.py`, registered
in `tools/read/__init__.py`. `TOOL_COUNT` +1.

## Tests

- Mod (`mod/test/test_game_feed.lua`): an alert sets
  `interrupt`; draining clears it; a firing sequence keeps
  `interrupt` unset; a running job is marked `interrupted`
  and stops.
- Python (`mcp/tests/tools/read/test_game_feed.py`):
  `take_game_feed` round-trips.

## Order

1. `lib/game_feed.lua` + event hooks in `control.lua`.
2. Batch cancellation in `lib/jobs.lua`.
3. `take_game_feed` operation + Python tool.
4. Docs: `docs/mcp/tools.md`, `docs/mod/api.md`, `README.md`
