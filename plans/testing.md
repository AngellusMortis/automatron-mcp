# Testing Plan

Three tiers, smallest first. FactorioTest (GlassBricks/FactorioTest) runs
tests _inside_ Factorio, headless, via `factorio-test-cli` (Node). It is e2e
only: there is no mock layer, and Factorio's API (`game`, `script`, `storage`,
`defines`, `prototypes`) is a global C++ surface.

## 1. MCP unit tests — mock what we need

Pure Python, no Factorio. `pytest` (dev dependency in `mcp/pyproject.toml`),
`mcp/tests/`.

- `Bridge.command` / `Bridge.call`: fake `socket.create_connection` returning
  a scripted packet stream (auth OK, response with matching `id`, `ok`
  false, duplicate `id` retry). Assert wire format, `BridgeError` on bad
  packet size / `ident == -1` / missing `id`, and that a retry reuses the
  same `request_id`.
- `__main__.main`: monkeypatch `os.environ` + `Bridge` + `create_server`.
  Assert `FACTORIO_RCON_PASSWORD` vs `FACTORIO_RCON_PASSWORD_FILE`
  mutual-exclusion, file read (BOM-tolerant), host/port defaults.
- `server.py` tools: inject a fake `Bridge` whose `call` returns canned
  dicts; assert each tool forwards the right operation/params and wraps
  `BridgeError` in `ToolError`.
- `just test mcp-unit` → `uv run --project mcp --no-sync pytest mcp/tests`.
  CI: `python.yml` (already runs pytest-less; add a `test` job).

## 2. FactorioTest e2e — no RCON, no MCP

Tests call the mod's `remote.add_interface("automatron-mcp").invoke`
directly, so no RCON and no Python. FactorioTest's headless mode loads a
bundled lab-tile save and exits; it cannot host RCON.

- Install `factorio-test-cli` as a dev dependency of a new `mod/package.json`
  (npm). Pin Factorio 2.1.28 in `mod/.factorio-version` (already done);
  FactorioTest needs 2.1.24+.

- Add test files under `mod/src/test/` (excluded from the zip by
  `.gitattributes` / `.releaserc` ignore — verify).

- Register in `mod/src/control.lua`:

  ```lua
  if script.active_mods["factorio-test"] then
      require("__factorio-test__/init")({ "test/operations" }, { load_luassert = true })
  end
  ```

- `just test mod` → `npx factorio-test run -p mod/src` (headless, exit 0/1).
  CI: new `lua-test.yml` — download headless Factorio once (cached),
  `npm ci`, run. Mirrors FactorioTest's own CI.

### Own driver (drop npm)

The CLI's only job in headless mode is: spawn Factorio, parse stdout.
The mod reads its run payload from `script.test_arg`, not from mod
settings, so `fmtk` is only needed for graphics mode. A driver (`.bin/test-mod`

- a `just test mod` recipe) can do the whole thing:
- Write `config.ini` (`write-data=<data dir>`) and symlink `mod/src` +
  the `factorio-test` mod into `<data dir>/mods`.
- Spawn: `factorio --test-save <save> --mod-directory <data dir>/mods -c
  <data dir>/config.ini --test-arg 'FACTORIO_TEST:{"mod":"automatron-mcp"}'`
  (`--test-save` + `--test-arg` need Factorio 2.1.24+; the save is the
  CLI's bundled 114 KB lab-tile `headless-save.zip` — extract it once and
  commit it, or generate one via `--scenario2map base/freeplay`).
- Parse stdout for `FACTORIO-TEST-EVENT:` lines and the final
  `FACTORIO-TEST-RESULT:passed|failed` line (the mod calls
  `script.finish_test(passed)` itself). Exit 0/1, kill on 15 s of silence.
- Same driver, different launch args, covers tier 3: start a real headless
  server with RCON (`--start-server-load-latest`, `rcon` in
  `server-settings.json`) and drive `Bridge` from Python against it.
  More control over the server than FactorioTest's `--test-save` gives.
- Operations are the contract: `ping` / `help` (version fields, sorted
  capability list), `agent_status`, `respawn_agent`, `move_to`,
  `mine_entity`, `craft`, `place_entity`, `transfer_items`,
  `entity_inventory`, `configure_entity`, `get_world`, and the
  request-cache (same `id` twice returns the cached response).

## 3. Full e2e — MCP + mod over RCON

The MCP talks Source RCON to a _running_ server. FactorioTest cannot do
this; a real headless server can.

- Run the official Factorio headless server (`--start-server-load-latest`,
  `server-settings.json` with `rcon` enabled on port 27075).
- Install `automatron-mcp` mod; start the server.
- Python tests (`mcp/tests/integration/`) drive `Bridge` directly:
  `call("ping")`, `call("move_to", ...)`, assert JSON shape and `ok`.
- `just test e2e` → start server, wait for RCON, run pytest, stop server.
  CI: `e2e.yml` — Factorio download cached, server in background, pytest,
  kill.

### RCON gap

`Bridge` sends `/automatron-mcp <json>` and parses stdout lines. Over RCON
the response comes back as RCON output, not stdout — already the case; the
server just needs `rcon` enabled in `server-settings.json`. No mod change
needed.

### Container harness (extending `factoriotools/factorio`)

`factoriotools/factorio:2.1.28` (`factoriotools/factorio-docker`) already
runs the headless server: `/opt/factorio/bin/x64/factorio` as uid 845,
`/factorio/{mods,config,saves}`, RCON on 27015 (`--rcon-port`, password
from `/factorio/config/rconpw`), entrypoint generates a save and starts
`--start-server-load-latest`. A test image just layers on top:

- `test/Dockerfile` (`FROM factoriotools/factorio:2.1.28`): install the
  `factorio-test` mod zip into `/factorio/mods`, copy `mod/src` (bind
  mount in dev, baked in CI), drop a `server-settings.json` with RCON
  enabled and a fixed `rconpw`.
- `test/compose.yml`: one `factorio` service (server) + one `mcp` service
  (existing `mcp/Dockerfile` `prod` target, `FACTORIO_RCON_PASSWORD_FILE:
  /factorio/config/rconpw` bind-mounted from the server volume). The
  existing uid-845 note in `mcp/Dockerfile` is exactly why this works:
  the MCP container reads the server's `rconpw`.
- `just test e2e`: `docker compose -f test/compose.yml up --abort-on-container-exit`,
  wait for the RCON port, run pytest, stop. CI: `e2e.yml` builds the test
  image once (cached), runs compose, no npm anywhere.
- Tier 2 (FactorioTest) fits the same image: override the entrypoint to
  `factorio --test-save … --test-arg 'FACTORIO_TEST:{…}'` and parse
  `FACTORIO-TEST-RESULT:` from the container log — same driver, no
  separate host binary.
