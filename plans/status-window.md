# AI engineer status window

An all-in-one in-game window showing what the AI engineer is doing,
reusing the camera panel's UI patterns (`mod/src/lib/camera.lua`).

## Rules

- One commit, `feat(...)` prefix, named permission before any commit.
- Every new operation touches every layer: `mod/src/lib/*.lua`,
  `mod/src/control.lua`, `mcp/src/automatron_mcp/tools/<group>/<module>.py`,
  `mod/test/test_*.lua` (+ `mod/test/main.lua`),
  `mcp/tests/tools/<group>/test_<module>.py`,
  `mcp/tests/integration/test_ping.py` `TOOL_COUNT`, tool counts and
  docs (`README.md`, `docs/mcp/index.md`, `docs/mcp/tools.md`,
  `docs/mod/api.md`).
- Validate with `just lint --check`, `just test mcp`, `just test mod`,
  `just test e2e --ci`, `just lint docs`.

## UI (same shape as the camera)

- New module `mod/src/lib/status_window.lua`, registered in
  `mod/src/control.lua` next to `camera` (L312, L536, L543, L586,
  L595–596).
- Toolbar button in the `mod_gui` button flow, like
  `camera.update_toolbar`: a sprite-button, idempotent, gated by
  `scopes.enabled("player")` and a per-player setting
  (`automatron-mcp-status-button`), toggled when the panel is open.
- Panel in `player.gui.left` (`automatron_status_panel`), built like
  `camera.toggle`: `player.gui.left.add{type = "frame", ...}`.
- Transient state in `s.status_window = {open = {}, players = {}}`,
  keyed by `player.index`, preferences holding the `LuaPlayer` itself
  (as `camera.preferences` does), never a GUI element or name.
- Gating like `camera.eligible_engineer`: connected, character
  controller, alive unowned `character` entity on the same surface
  and force. No engineer, no data — the panel says so.
- Refresh on `on_tick` (throttled, like `camera.tick`), not on a
  background timer.

## Contents

- **Mode**: Follow / Autonomy / Stay, from the executor's current
  intent (`s.action` in `mod/src/tools/player/state.lua`).
- **Health and progress**: health bar, current action and its
  progress (`s.action` / `s.last_action`).
- **Current action**: type, status and detail, from `player_status`.
- **Inventory summary**: main-inventory counts from `player_status`
  (`inventory`, `crafting_queue`).
- **Suggestions**: read-only hints (unpowered machines, buildable
  ghosts) from `attention`, never actions.
- **Task queue**: pending `conversation` claims and the executor's
  queued replies.
- **Pending approval requests**: exact parameters and Approve/Reject
  buttons, like the approval window. Prerequisite: the approval
  window (`~/private/automatron-mcp/approval.md`), which *restricts
  and gates* what the AI may do autonomously — this window only
  displays and clicks.

## Tests

- Panel opens only for an eligible player and closes on scope off.
- Mode, health, action and inventory refresh on tick.
- Approve/Reject consume the approval exactly once.
