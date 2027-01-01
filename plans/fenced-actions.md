# Fenced actions

Every mutating action carries a `fence{world, revision, next,
chatEventId}`; a stale save or action is rejected instead of
silently building on a lie. The agent reads, walks over, and
the player emptied the chest — the fence rejects the action.

Source: Factory Crewmate 0.2.3 `commands/dispatch.lua:140-142,
186,195-221` and Facmandu `action-engine.lua:347-465`
(inspect-then-apply: mutation fails if `expectedSourceGhost`/
`direction`/`recipe` changed). See
`~/private/automatron-mcp/analysis/factory-crewmate.md` and
`~/private/automatron-mcp/analysis/facmandu.md`.

## Rules

- A fence is a check, not a fix: it rejects, the agent re-reads.
- `revision` is a single counter per save, bumped on every
  mutation — not per entity. Cheap, and a stale read is stale
  against the whole save, not one chest.
- Fences only guard `player` and `write` tools. Read tools
  never fence.
- `chatEventId` is optional: only chat-asked actions carry one.
  A newer chat message invalidates older competing actions.

## Current state (do not rewrite from scratch)

- `observe` (`mod/src/tools/read/world.lua:58`) returns entity
  records with no revision.
- `mod/src/lib/jobs.lua` already dedups retries by `request_id`
  (idempotent steps), but nothing checks staleness.
- Python tools take `locals_to_params(locals())` — a fence is
  one more parameter, not a new transport.

## 1. Revision counter (mod)

`storage.revision`, bumped in one place: the request dispatcher
in `mod/src/control.lua` increments it after every mutating
operation (write + player groups). Read operations do not bump.

## 2. `observe` returns the revision

`observe` adds `revision = storage.revision` to its result.
Python `ObserveResult` gains `revision: int = 0`.

## 3. Fence on mutating tools

Each `player`/`write` operation accepts optional
`fence_revision` (and `chat_event_id`). The handler compares
before running:

- `fence_revision` present and `~= storage.revision` → error
  `stale fence: revision <n> expected <m>`, no mutation.
- `chat_event_id` present and a newer one is stored → same
  error.

Python tools forward `fence_revision=None` by default (no fence
when omitted — a signature default is always sent, `None` lets
the mod decide, per `AGENTS.md`).

## 4. Inspect-then-apply (Facmandu variant)

For `place_entity` and `wire_connect`: accept optional
`expected` (`{direction, recipe, ghost}`); if the entity at the
position differs, error `inspect again` instead of placing.
This is the same fence at entity granularity, for the two tools
where a revision is too coarse.

## Tests

- Mod (`mod/test/test_fences.lua`): a mutating call with a stale
  `fence_revision` errors and leaves the save unchanged; a
  fresh revision succeeds; `observe` reports the bumped
  revision after a mutation.
- Python (`mcp/tests/tools/read/test_world.py` and
  `mcp/tests/tools/player/test_placement.py`): `revision`
  round-trips; `fence_revision` forwards when set.

## Order

1. Revision counter + dispatcher bump.
2. `observe` revision + Python type.
3. Fence check in `player`/`write` handlers.
4. `expected` on `place_entity` / `wire_connect`.
5. Docs: `docs/mcp/tools.md`, `docs/mod/api.md`, `README.md`
