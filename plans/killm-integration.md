# KillM integration plan

Pull in the worthwhile pieces from the KillM fork (claudio_sbc, Mod Portal
`killm`, 0.1.34) into Automatron MCP. Each item is its own commit, so
semantic-release bumps and writes the changelog from the commit type.

Source of truth: `~/Downloads/killm_0.1.34.zip`, extracted to
`/tmp/killm/killm_0.1.34/`.

## Rules

- One commit per item. Commit messages are conventional:
  `feat(mod): …`, `fix(mod): …`, `feat(mcp): …`, `fix(mcp): …`.
  Only commits touching `mod/src/` bump the mod; only `feat`/`fix` (and
  `!`/`BREAKING CHANGE:`) bump anything.
- No change to a commit's scope unless the item needs it. `mod/src/` changes
  go in the mod commit; `mcp/src/` changes go in the MCP commit.
- Tests are part of the item, not a follow-up: mod tests in `mod/test/`
  (`test_*.lua`), MCP tests in `mcp/tests/`, e2e in `mcp/tests/integration/`.
- Do not copy KillM's naming: keep `automatron-mcp` / `/automatron-mcp` /
  `automatron_mcp`. No `facllm`, `killm`, `FacLLM` or Portuguese UI strings.
- Attribute claudio_sbc in every commit: the commit body names the KillM
  version it came from (e.g. `KillM 0.1.16 by claudio_sbc`), and the
  generated changelog entry keeps it. Add a `KillM` section to `CREDITS.md`
  (Mod Portal user `claudio_sbc`; no GitHub link exists).

## Order

1. Pathfinding collision mask (fix) — done
2. Walk goal arrival (fix) — done
3. Inventory free slots (fix) — done
4. `deconstruct_entity` (feature) — done
5. `production_stats` (feature) — done
6. `attention` (feature) — done
7. `plan_production` (feature) — remaining

Chat is a separate plan: `plans/killm-chat.md` (maybe).

## 1. Pathfinding collision mask — `fix(mod): pathfinding routes around factory floors`

KillM 0.1.16. `agent.lua` calls `surface.request_path` with no collision
mask, so the agent routes over belts, pipes and rails.

- Add the `object` collision layer to the `request_path` call in
  `mod/src/lib/agent.lua` (`move_to`), matching the layers
  `entity_blocks_character` already treats as blocking.
- Mod test (`mod/test/test_agent.lua` or new `test_path.lua`): a belt placed
  between spawn and goal forces a detour, not a walk over the belt.

## 2. Walk goal arrival — `fix(mod): walk finishes on the goal`

KillM 0.1.34. `agent.lua` only succeeds when the agent is within `within`
(default 0.5) of the goal; a path ending just outside tolerance fails with
"Path ended before goal".

- When the path is exhausted and the agent is within reach of the goal
  (or the next waypoint is the last), stop as `succeeded` instead of
  failing.
- Mod test: `move_to` with a goal whose path ends outside `within` still
  reports `succeeded`.

## 3. Inventory free slots — `fix(mod): report exact free slots` — done

KillM 0.1.14. `entity_inventory` reported `empty_slots = inv.count_empty_stacks()`,
which ignores inventory-bar limits and misleads capacity checks.

- Add `free_slots` (empty stacks before the bar) alongside `empty_slots`,
  plus `bar`. Done in `mod/src/lib/agent.lua`.
- Mod test: a chest (no bar) reports `free_slots == empty_slots` and
  `bar == slots + 1`. The bar path itself cannot be exercised headless:
  the AI character's main inventory has no bar, and headless mode has no
  `game.create_player`.

## 4. `deconstruct_entity` — `feat(mod): deconstruct_entity operation` — done

KillM 0.1.23. Marks the target for deconstruction when the engine allows
it, then mines it for real. Works on minable wrecks such as
`crash-site-spaceship` that carry the `not-deconstructable` flag.

- Operation in `mod/src/lib/agent.lua`: `deconstruct_entity` marks via
  `order_deconstruction` (pcall'd, so un-deconstructable targets still
  mine), then runs the existing `mine` action with `require_marked` set.
- MCP tool `deconstruct_entity` in `mcp/src/automatron_mcp/server.py`.
- Mod test: deconstruct a stone furnace and confirm the item lands in
  the agent inventory (the lab save has no `crash-site-spaceship`, so the
  un-marked wreck path is covered by the pcall only). MCP unit test.

## 5. `production_stats` — `feat(mod): production_stats operation` — done

KillM 0.1.12. Per-surface production flow statistics, read-only, for
rate-verified production goals.

- Operation in `mod/src/lib/world.lua`: per-surface counts of items
  produced/consumed via `force.get_item_production_statistics(surface)`.
- MCP tool `production_stats` in `server.py`.
- Mod test: an untouched item reports zero flow with the right
  `item`/`surface`/`tick` (the lab save has no resource patches, so no
  miner can mine). MCP unit test.

## 6. `attention` — `feat(mod): attention operation` — done

KillM 0.1.12. Compact, attention-focused perception: machine status
summary, nearest-first action list, power grid health, research state,
game phase, ghost and deconstruction counts.

- New `mod/src/lib/attention.lua` (ported from KillM's `attention.lua`,
  minus `production_stats`, already item 5), wired into `control.lua`
  and the coverage install.
- MCP tool `attention` in `server.py`.
- Mod test: a placed machine and a ghost are reported, and the action
  list is nearest-first. MCP unit test.

## 7. `plan_production` — `feat(mod): plan_production operation`

KillM 0.1.12. Read-only in-mod production planner: AND/OR search over
installed recipes, machines, resources and the technology tree, returning
dependency tree, missing research path, buildable machine choice and
rate-based machine counts.

- New `mod/src/lib/planner.lua`: AND/OR search over
  `prototypes.recipe`, machine prototypes, resource prototypes and
  `prototypes.technology`, returning the dependency tree, missing
  research, machine choice and rate-based counts.
- New MCP tool `plan_production` in `server.py`.
- Mod test: plan iron plate, assert the tree includes iron ore and the
  counts match the rate. MCP unit test.

## Explicitly not pulled in

- Approval window, autonomy controller (`defend_shoot`, Follow/Stay),
  GUI panel, top-bar button, timelapse, spectator camera, `/ia` chat
  (see `plans/killm-chat.md`), `get_activity` liveness (covered by `ping`).
