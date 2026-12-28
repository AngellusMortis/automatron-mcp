# Issues

## Camera `no-viewer` and `storage.automatron_mcp` never persists

**Status:** Open. Out of scope for the current working tree; fix in a follow-up.

**Observed (2026-12-28, manual test against `just server` / `just mcp`):**

- `request_camera_shot` with `preset: "overview"` returns
  `{"status": "no-viewer", "tick": …}` even after the human clicks
  **"Allow remote shots"** in the Engineer camera panel. The panel stays
  open and the button toggles, but `camera.shot` still sees no owner.
- `execute_lua` probing `storage.automatron_mcp` returns `has_s: false`
  (no `camera`, no `agent`), even immediately after a successful
  `get_agent_status` call. The mod's `state()` creates
  `storage.automatron_mcp` on every dispatch, and the heartbeat pings
  `ping` every 2s, yet the table is absent on the next read.
- **GUI buttons do not work.** The **Close** button does not close the
  panel (the window stays open), and the **Allow remote shots** button
  does not stick. Every handler (`gui_click`, `selection_changed`,
  `text_changed`) gates on `panel_event` (`lib/camera.lua:68-78`), which
  requires `s.camera` and `camera.open[player.index]`. With
  `storage.automatron_mcp` missing, `s.camera` is nil on the next tick
  and every click silently no-ops.

**Suspects:**

- The mod's `state()` (`mod/src/control.lua:194-197`) assigns
  `storage.automatron_mcp`, but something resets or replaces `storage`
  between dispatches — e.g. the save being reloaded, a second
  `control.lua` loaded under a different mod name, or a `storage`
  reset on `on_configuration_changed`. The mounted mod in the server
  container (`/mods/automatron-mcp`, version 0.4.0) is the only copy.
- `camera.shot` reads `s.camera` from `state()`, so if `s` is rebuilt
  from scratch each dispatch, `owner_index` set by `gui_click` is lost.

**Next steps:**

- Dump `storage` keys and `game.tick` from `execute_lua` immediately
  before and after a `ping` dispatch to see when `automatron_mcp`
  disappears.
- Check whether `on_init` / `on_configuration_changed` or the
  FactorioTest harness resets `storage` on tick.
- Verify `gui_click` actually fires (watch for the button caption
  change) and that `camera.open` is populated when the panel is open.
