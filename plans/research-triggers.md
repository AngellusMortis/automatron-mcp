# Research-trigger progress

Report how far along a craft-item research trigger is, in the
existing `research_status` read tool. No new tool, no new
operation.

Source: Agentic Companion 0.4.2 `observe.lua:123-145`
(`~/private/automatron-mcp/analysis/agentic-companion.md`).

## Rules

- Read-only: `research_status` must not change the save.
- A trigger is a technology whose prototype has
  `research_trigger.type == "craft-item"`. `kill-entity` and
  `place` triggers are out of scope for this step — the engine
  exposes no counter for them and counting kills would need a
  global event hook.
- `done` counts crafts by **anyone** on the force, not just the
  engineer: a trigger is a force-level gate, so a human crafting
  the item advances it too.

## Current state (do not rewrite from scratch)

`mod/src/lib/research.lua` already walks `force.technologies`
and deliberately **excludes** trigger techs from `available`
(`research.lua:62`). `research_status` returns `current`,
`progress`, `queue`, `available`, and one `technology` entry.
There is no craft counter anywhere in the mod.

## 1. Count crafts

`control.lua` already registers `on_tick` and `on_player_created`
handlers. Add:

- `script.on_event(defines.events.on_player_crafted, ...)`
  (and `on_robot_crafted` if a robot can craft a trigger item;
  verify in the test).
- Accumulate into `storage.craft_totals[item_name] = count`.
  Cap the table: drop entries for items whose only trigger tech
  is already researched (check on read, not on craft — the
  craft hook must stay cheap).

`storage` is already the mod's persistence (`lib/jobs.lua`
pattern). No migration needed: a missing table reads as `{}`.

## 2. Report triggers in `research_status`

In `lib/research.lua`, add a `triggers` field:

```lua
triggers = {
  {name = "steel-processing", item = "steel-plate",
   need = 20, done = 13, researched = false},
}
```

- One entry per unresearched, enabled craft-item trigger tech,
  sorted by `name`.
- `need` from `tech.prototype.research_trigger.count` (default 1).
- `done` from `storage.craft_totals[item]` (default 0), capped
  at `need` so the agent sees `need == done` when complete.
- `researched` from `tech.researched` — keep the entry after
  research finishes? No: drop it once researched, matching
  `available`'s behaviour. A finished trigger is not progress.
- `research_status` with `p.technology` gets the same entry
  under `technology.trigger` (nil for non-trigger techs).

## 3. Python + types

- `ResearchStatusResult` in `mcp/src/automatron_mcp/types.py`:
  add `triggers: list[ResearchTrigger]` (empty list default so
  `_omit_unset` keeps it out when there are none).
- No change to `tools/read/research.py` — the operation name
  and parameters are unchanged, so `TOOL_COUNT` stays.

## Tests

- Mod (`mod/test/test_research.lua`): a craft-item trigger tech
  with `need = 2` shows `done = 0`, then `done = 1` after one
  `on_player_crafted` event, `done = 2` (capped) after two,
  and the entry disappears once `force.research` completes it.
  A `kill-entity` trigger tech is absent. A save loaded with no
  `storage.craft_totals` returns `done = 0` without error.
- Python (`mcp/tests/tools/read/test_research.py`): the
  `triggers` list round-trips through `ResearchStatusResult`.

## Order

1. Craft counter in `control.lua`.
2. `triggers` in `lib/research.lua`.
3. Types + tests.
4. Docs: `docs/mcp/tools.md` `research_status` section,
   `docs/mod/api.md` operation list, `README.md` only if the
   tool count changes (it does not).
