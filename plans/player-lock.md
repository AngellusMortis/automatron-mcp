# Player lock: agent-held control of Automatron

An agent acquires a lock to control the Automatron player (all
`player` tools), holds it only while it is actively using them, and
loses it when it goes quiet.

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
- No upstream reference: this is original, not ported.

## Lock

- **Mod**: `lib/player_lock.lua` — state in `storage.automatron_mcp`
  (`player_lock = {holder, expires_tick}`), survives save/load.
  - `acquire_player_lock` — takes the lock (stealing it from a previous
    holder is allowed; last writer wins) and sets the expiry.
  - `release_player_lock` — drops the lock, only when held.
  - `touch` — refreshes the expiry; called on every `player` operation.
  - `held` — whether a lock is held and unexpired at `game.tick`.
- **Expiry**: 5 minutes of game time (`3600 * 5` ticks) after the last
  `player` operation. No background tick needed: `held` checks
  `game.tick < expires_tick` lazily, so an expired lock is just dead
  state. A long-running action (e.g. a `move_to` path) does not
  refresh the lock — only a new operation does.
- **Blocking**: while a lock is held, every `player` operation except
  `acquire_player_lock` and `release_player_lock` fails with
  `player_lock_held` when the caller has not acquired it. The lock
  holder is identified by the MCP-side agent name (the `agent` field
  already pushed by the heartbeat / `register_agent`); the mod stores
  the holder name, and each `player` operation carries the caller's
  name via the existing `agent` param.
- **Python**: `tools/player/state.py` — `acquire_player_lock(agent)`,
  `release_player_lock(agent)`; `get_agent_status` reports
  `player_lock_held` and `player_lock_holder`.
- **Tests**: acquire blocks a second holder's `move_to` and `craft`;
  release restores; a `player` operation refreshes the expiry; expiry
  after 5 minutes of no use frees the lock.

## Notes

- `read` tools never touch the lock (they do not mutate the player).
- `write` tools do not take the lock (they act directly, not through
  the character).
- The `player` scope setting still gates everything: lock or no lock,
  `player` off means no `player` operations.
