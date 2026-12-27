# Testing Plan

Three tiers, smallest first. FactorioTest (GlassBricks/FactorioTest) runs
tests _inside_ Factorio, headless, via `factorio-test-cli` (Node). It is e2e
only: there is no mock layer, and Factorio's API (`game`, `script`, `storage`,
`defines`, `prototypes`) is a global C++ surface.

## 1. MCP unit tests — mock what we need ✅ done

Pure Python, no Factorio. `pytest` (dev dependency in `mcp/pyproject.toml`),
`mcp/tests/` — 47 tests, written from public interfaces (private members
only for mocking/asserts). Shared fakes live in `mcp/tests/conftest.py`.

- ✅ `Bridge.command` / `Bridge.call` (`test_bridge.py`, 19 tests): fake
  `socket.create_connection` returning a scripted packet stream (auth OK,
  response with matching `id`, `ok` false, duplicate `id` retry). Assert
  wire format, `BridgeError` on bad packet size / `ident == -1` / missing
  `id`, and that a retry reuses the same `request_id`.
- ✅ `cli` (`test_cli.py`, 8 tests): `__main__.py` is just a delegate to
  `automatron_mcp.cli.main`, so the env → `Bridge` → heartbeat → server
  logic lives in `cli.py` and is tested there: `FACTORIO_RCON_PASSWORD`
  vs `FACTORIO_RCON_PASSWORD_FILE` mutual-exclusion, file read
  (BOM-tolerant), host/port defaults.
- ✅ `server.py` tools (`test_server.py`, 18 tests): inject a fake `Bridge`
  whose `call` returns canned dicts; assert each tool forwards the right
  operation/params and wraps `BridgeError` in `ToolError`. Tools are
  invoked through the public `MCPServer.call_tool`.
- ✅ `just test mcp` → `.bin/test` → `uv run --project mcp --no-sync pytest
mcp/tests`. CI: `python.yml` `test` job.
- ✅ Dependabot (`.github/dependabot.yml`) groups Python updates: `ruff`,
  `ty`, `pytest` (+ `pytest-*` plugins), `everything-else`; all entries
  (pip and github-actions) wait 14 days for a release before bumping.

## 2. Test harness: standalone FactorioTest container ✅ done

`test/` is completely standalone: `Dockerfile`, `factorio-test-runner`,
`CHANGELOG.md`, `.releaserc`, `.release-notes.js`. It knows nothing
about this repo — take the directory and it works. It runs the Factorio
tests (step 3); Python tests run on the host, not in here (step 5).

### The image: `test/Dockerfile`

`FROM factoriotools/factorio:2.1.28` (`factoriotools/factorio-docker`):
`/opt/factorio/bin/x64/factorio` as uid 845, `/factorio/{mods,config,saves}`,
entrypoint generates a save and starts `--start-server-load-latest`.
Layer on top:

- ✅ `factorio-test` mod, built from source into `/opt/factorio-test`
  (headless `factorio-test` needs 2.1.24+; the base image is 2.1.28).
  The mod portal download needs account credentials, and the CLI only
  reuses a mod it finds as a directory (user-managed) — a zip would be
  re-downloaded on every run. Commit `5696d37d` pins mod 3.2.0, the
  version `factorio-test-cli` 3.9.0 uses.
- ✅ `factorio-test-cli` via npm — isolated to this image only. Its job in
  headless mode is just: spawn Factorio, parse stdout. The mod reads its
  run payload from `script.test_arg`, not from mod settings, so `fmtk`
  is only needed for graphics mode.
- ✅ A fixed `rconpw` (`/factorio/config/rconpw`); the base image's
  entrypoint always passes `--rcon-port` (27015) and `--rcon-password`
  but RCON is only enabled when `server-settings.json` carries
  an `rcon` key — the `server` mode writes it, off by default (step 5).
- ✅ Nothing else baked in: the mod is bind-mounted at runtime, so edits
  take effect without rebuilding.

### Publishing: monorepo tagging

The test container is published to GHCR like the MCP container, under a
monorepo tagging scheme (one prefix per artifact, one workflow per
prefix):

| Tag               | Triggers             | Publishes                               |
| ----------------- | -------------------- | --------------------------------------- |
| `mcp-v<version>`  | `container-mcp.yml`  | `ghcr.io/angellusmortis/automatron-mcp` |
| `mod-v<version>`  | `release-mod.yml`    | Factorio mod portal (semantic-release)  |
| `test-v<version>` | `container-test.yml` | `ghcr.io/angellusmortis/factorio-test`  |

✅ `mcp-v*`, `mod-v*` and `test-v*` are implemented: `test/.releaserc`
(tagFormat `test-v${version}`, `test/.release-notes.js` so the
changelog drives the release), `container-test.yml`, and the `test`
option in `release-container.yml`. Tagging is manual for the
containers (e.g. `git tag mcp-v0.1.3`); the mod release bumps `info.json`
and tags `mod-v<version>` via semantic-release.

### The runner: `test/factorio-test-runner`

✅ `test/factorio-test-runner` picks the mode from an argument and
returns the result as the container's exit code:

- ✅ **test** (`just test mod`): run `factorio-test` headless against the
  bind-mounted mod, parsing `FACTORIO-TEST-EVENT:` /
  `FACTORIO-TEST-RESULT:passed|failed` lines from stdout. The mod calls
  `script.finish_test(passed)` itself; exit 0/1, kill on 15 s of silence.
- ✅ **server** (`docker compose --profile test run test server`):
  start the headless server with RCON opt-in (`RCON=true`), for step 5's
  host-run Python tests. No Python in the container.

## 3. FactorioTest mod tests — no RCON, no MCP ✅ done

Tests call the mod's `remote.add_interface("automatron-mcp").invoke`
directly, so no RCON and no Python. FactorioTest's headless mode loads a
bundled lab-tile save and exits; it cannot host RCON.

- Add test files under `mod/test/` (outside `mod/src/`, so the release
  zip never includes them) and register in `mod/src/control.lua`:

    ```lua
    if script.active_mods["factorio-test"] then
        require("__factorio-test__/init")({ "test/main" }, { load_luassert = true })
    end
    ```

- Operations are the contract: `ping` / `help` (version fields, sorted
  capability list), `agent_status`, `respawn_agent`, `move_to`,
  `mine_entity`, `craft`, `place_entity`, `transfer_items`,
  `entity_inventory`, `configure_entity`, `get_world`, and the
  request-cache (same `id` twice returns the cached response).

## 4. Code coverage ✅ done

Python and Lua both, since neither is conventional here. Neither enforces
any threshold — they only generate reports. The standard format is Cobertura
XML (`coverage.xml`), so any existing coverage tooling can consume it; in
CI the percentages also go into the GitHub job summary as Markdown.

- **Python**: `coverage` in the `mcp` dev group; `just test mcp` runs
  pytest under `coverage run --source=automatron_mcp` and emits
  `coverage.xml` (Cobertura) plus a text report. No `--fail-under`.
- **Lua**: `debug.sethook` is stripped from Factorio's LuaJIT and
  `game.write_file` does not exist, so `mod/test/coverage.lua` wraps every
  exported entry point (all `M.operations` handlers plus the `M.*`
  tick/event functions) with a hit counter, installed from `control.lua`
  before the operations registry is built. `after_test_run` flushes
  `file:function:hits` lines via `helpers.write_file` to the data dir's
  `script-output/`. A host-side `.bin/coverage` (stdlib Python) reads the
  stats, emits `mod/coverage.xml` (Cobertura `<method>` per entry point)
  and an aligned Markdown table, appended to `$GITHUB_STEP_SUMMARY` in
  CI. Reports only — no threshold enforced.
- **CI**: `python.yml` `test` job and `mod.yml` append the Markdown
  table to `$GITHUB_STEP_SUMMARY` and upload `coverage.xml` as an
  artifact. The summary is informational only — no `fail_under`, no
  badge gate.
- Current: Python 100% (69 tests), Lua 86% (`agent`/`blueprints`/`world`
  100%, `camera` 36% — `toggle`/`selection_changed`/`text_changed`/
  `gui_click`/`player_left`/`player_removed`/`shot` need a connected
  player/GUI, which headless FactorioTest cannot provide; phase 5 e2e).

## 5. Full e2e — MCP + mod over RCON

The MCP talks Source RCON to a _running_ server. FactorioTest cannot do
this; a real headless server can.

- Run the test container's `server` mode with `RCON=true`
  (`--start-server-load-latest`, `server-settings.json` with `rcon`
  enabled on 27015).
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

### CI

`e2e.yml` builds the test image once (cached), then runs `just test mod`
and `just test e2e` — both are just `docker compose` runs of the same
image, no npm or Factorio download on the runner.
