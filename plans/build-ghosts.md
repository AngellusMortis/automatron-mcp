# `list_ghosts`: plan first, then execute

Build every entity ghost on the map before gathering, mining or
building anything else — a ghost is explicit intent from whoever
placed it. Plan once with `list_ghosts`, then loop: walk into
reach, `place_entity` the item on the ghost's position (placing
on a ghost revives it — tested 2027-01-01, ghosts 4 → 3),
confirm. No `build_ghost` tool: `place_entity` already does it.

## Rules

- One commit per step below, `feat(...)` prefix, named permission
  before any commit.
- Every new operation touches every layer: `mod/src/lib/*.lua`,
  `mod/src/control.lua`, `mcp/src/automatron_mcp/tools/<group>/<module>.py`,
  `mod/test/test_*.lua` (+ `mod/test/main.lua`),
  `mcp/tests/tools/<group>/test_<module>.py`,
  `mcp/tests/integration/test_ping.py` `TOOL_COUNT`, tool counts and
  docs (`README.md`, `docs/mcp/index.md`, `docs/mcp/tools.md`,
  `docs/mod/api.md`).
- Validate with `just lint --check`, `just test mcp`, `just test mod`,
  `just test e2e --ci`, `just lint docs`.
- No teleport: the engineer walks (`move_to`), like a player.
  `place_entity` on a ghost's position revives it (tested);
  `surface.create_entity` on the ghost's tile would collide,
  but `place_entity`'s `can_place_entity` check passes and the
  ghost is consumed.

## Current state (do not rewrite from scratch)

- `attention` with `initiative: true` lists buildable ghosts
  (`name`, `position`, `surface`) — 64-tile radius, cap 10, no
  required items. Not a plan: no full-surface list, no cost.
- `deploy_ghosts` (`mod/src/lib/jobs.lua`) is a stub: it records
  a job as `ready` and builds nothing.
- `place_entity` (`mod/src/tools/player/interaction/placement.lua`)
  checks `can_place_entity` and `build_distance`, then
  `surface.create_entity`. No `revive()` anywhere in `mod/src/`.
- The skill doc for this is not written yet; it lands in
  `task_optimizations/build_ghosts.md` once `list_ghosts` exists.

## 1. `list_ghosts` (read)

- `mod/src/tools/read/ghosts.lua`: every `entity-ghost` on the
  surface, sorted nearest-first from the engineer, each with
  `unit_number`, `ghost_name`, `position`, `surface`, and
  `items_to_place_this` (the items it costs). Read once; the
  caller does not re-scan mid-loop.
- `mcp/src/automatron_mcp/tools/read/ghosts.py`: `list_ghosts`.

## 2. `build_ghost` (player)

- `mod/src/tools/player/interaction/ghosts.lua`: by
  `unit_number`; asserts idle, same surface, within
  `build_distance`, and stock of `items_to_place_this`. Then
  `ghost.revive{raise_revive = true}` and remove the items from
  the engineer's inventory.
- `mcp/src/automatron_mcp/tools/player/interaction/ghosts.py`:
  `build_ghost`.

## 3. Skill doc

- Move `.agents/skills/play-factorio/build-ghosts.md` into
  `task_optimizations/build_ghosts.md` and wire it into
  `SKILL.md`: plan once with `list_ghosts`, then loop
  `move_to` → `build_ghost` → `get_action_status` until all
  done; stop and report when an item is missing, do not
  re-plan.

## Order

1 → 2 → 3. Step 3 only once steps 1–2 are tested against a real
ghost.
