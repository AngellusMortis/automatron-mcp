# AI engineer status in the Automatron panel

A status section added to the existing Automatron panel
(`mod/src/lib/automatron.lua`) showing what the AI engineer is
doing. Not its own window: no new module, toolbar button or
setting.

## Rules

- One commit, `feat(...)` prefix, named permission before any
  commit.
- No new operations: `player_status` already exists, so
  `TOOL_COUNT`, `mcp/src/automatron_mcp/tools/` and
  `docs/mcp/tools.md` are unchanged. What changes:
  `mod/src/lib/automatron.lua` (GUI only), locale entries,
  `mod/test/test_automatron.lua` (+ `mod/test/main.lua`),
  `docs/manual-testing.md`, and the docs that describe the panel
  (`docs/mod/index.md`, `README.md` if a behaviour is visible).
- Validate with `just lint --check`, `just test mcp`,
  `just test mod`, `just test e2e --ci`, `just lint docs`.

## UI (inside the existing panel)

- Add a status section to the `automatron_panel` frame between
  the camera view (with the unavailable label) and the bottom
  controls flow — image on top, status below it, then the
  preset/save/refresh/remote controls. Same frame, same
  lifecycle, same gating.
- Reuse `eligible_engineer` (connected, character controller,
  alive unowned `character` entity on the same surface and
  force). No engineer, no data — the section stays empty while
  the panel shows the unavailable label.
- Read-only display: no new click handlers, no new transient
  state in `s.automatron`.
- Refresh on `on_tick` through `automatron.tick` — no new timers
  or event handlers.

## Contents

- **Health and progress**: health bar, current action and its
  progress (`s.action` / `s.last_action`).
- **Current action**: type, status and detail.
- **Inventory summary**: main-inventory counts (`inventory`,
  `crafting_queue`).

Mode (Follow / Autonomy / Stay), suggestions, task queue and
approval requests belong to the conversation GUI / executor flow
(`plans/executor.md`), not this panel.

## Tests

- The status section refreshes on tick: health, action and
  inventory.
- With no eligible engineer, the section shows nothing.
- The panel opens only for an eligible player and closes on
  scope off (regression).
