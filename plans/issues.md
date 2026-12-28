# Issues

## Camera `no-viewer` and `storage.automatron_mcp` never persists

**Status:** Resolved (2026-12-28).

**Observed (manual test against `just server` / `just mcp`):**

- `request_camera_shot` with `preset: "overview"` returned
  `{"status": "no-viewer", "tick": …}` even after clicking **"Allow remote
  shots"** in the Engineer camera panel.
- `execute_lua` probing `storage.automatron_mcp` returned `has_s: false`
  (no `camera`, no `agent`), even immediately after a successful
  `get_agent_status` call.
- **GUI buttons did not work.** The **Close** button did not close the
  panel, and **Allow remote shots** did not stick.

**Root cause:**

- `script.on_event` _replaces_ the previous handler for the same event ID,
  it does not stack. `mod/src/control.lua` registered `on_gui_click`
  twice — `camera.gui_click`, then `conversation_gui.gui_click` — so only
  the chat handler survived and every camera button silently no-oped.
  The drop-down and textfield used singly-registered events, which is
  why they worked. `listen()` now takes a handler list and dispatches to
  all of them.
- The `execute_lua` probe was a red herring: `/silent-command` runs in a
  fresh Lua state whose `storage` is a different global. The mod's
  `storage.automatron_mcp` persisted all along (a duplicate `/mcp`
  dispatch with the same `id` returned the same cached `tick`).

**Verification:**

- `just test mod` (72 tests, including `mod/test/test_camera.lua`).
- Live: volunteer in the panel, then `just camera` prints `queued` and
  the PNG lands in the client's `script-output/automatron_camera/`.
