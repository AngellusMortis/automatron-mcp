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

## 2. Test harness: all-in-one test container

One container, built on `factoriotools/factorio:2.1.28`, runs every
Factorio test (tiers 3 and 4). Nothing test-related is installed on the
host: no Factorio binary, no Node/npm, no Python. The container is built
once (cached), the repo is bind-mounted in, and the container runs the
tests and returns the result as its exit code.

### The image: `test/Dockerfile`

`FROM factoriotools/factorio:2.1.28` (`factoriotools/factorio-docker`):
`/opt/factorio/bin/x64/factorio` as uid 845, `/factorio/{mods,config,saves}`,
entrypoint generates a save and starts `--start-server-load-latest` with
RCON on 27015 (password from `/factorio/config/rconpw`). Layer on top:

- `factorio-test` mod zip into `/factorio/mods` (headless `factorio-test`
  needs 2.1.24+; the base image is 2.1.28, and `mod/.factorio-version`
  already pins it).
- `factorio-test-cli` via npm — isolated to this image only. Its job in
  headless mode is just: spawn Factorio, parse stdout. The mod reads its
  run payload from `script.test_arg`, not from mod settings, so `fmtk`
  is only needed for graphics mode.
- A Python 3.15 + `uv` toolchain (the `mcp/Dockerfile` `base` layer) for
  the RCON pytest tier: `Bridge` over RCON, `FACTORIO_RCON_PASSWORD_FILE:
  /factorio/config/rconpw`.
- A `server-settings.json` with `rcon` enabled and a fixed `rconpw`.
- **No** `mod/src`, `mcp/`, or test files baked in: they are bind-mounted
  at runtime (dev and CI alike), so edits take effect without rebuilding.

### Publishing: monorepo tagging

The test container is published to GHCR like the MCP container, under a
monorepo tagging scheme (one prefix per artifact, one workflow per
prefix):

| Tag | Triggers | Publishes |
| --- | --- | --- |
| `mcp-v<version>` | `container.yml` | `ghcr.io/angellusmortis/automatron-mcp` |
| `mod-v<version>` | `release-mod.yml` | Factorio mod portal (semantic-release) |
| `test-v<version>` | `container.yml` (test job) | `ghcr.io/angellusmortis/automatron-mcp-test` |

`mcp-v*` and `mod-v*` are implemented; `test-v*` is documented here only —
the test container workflow lands with the harness itself. Tagging is
manual (e.g. `git tag mcp-v0.1.3`); the mod release bumps `info.json` and
tags `mod-v<version>` via semantic-release.

### The runner: `test/compose.yml` + a single entrypoint

One service, `test`, bind-mounting the repo at `/workspaces/automatron-mcp`.
Its entrypoint (a `.bin/test-container` script) picks the mode from an
argument and returns the result as the container's exit code:

- **FactorioTest** (`just test mod`): run `factorio-test` headless
  against the bind-mounted `mod/src`, parsing `FACTORIO-TEST-EVENT:` /
  `FACTORIO-TEST-RESULT:passed|failed` lines from stdout. The mod calls
  `script.finish_test(passed)` itself; exit 0/1, kill on 15 s of silence.
- **RCON e2e** (`just test e2e`): start the headless server with RCON,
  wait for the RCON port, then run the Python `Bridge` tests from
  `mcp/tests/integration/` (`call("ping")`, `call("move_to", ...)`,
  assert JSON shape and `ok`), then stop the server.

## 3. FactorioTest e2e — no RCON, no MCP

Tests call the mod's `remote.add_interface("automatron-mcp").invoke`
directly, so no RCON and no Python. FactorioTest's headless mode loads a
bundled lab-tile save and exits; it cannot host RCON.

- Add test files under `mod/src/test/` (excluded from the zip by
  `.gitattributes` / `.releaserc` ignore — verify) and register in
  `mod/src/control.lua`:

  ```lua
  if script.active_mods["factorio-test"] then
      require("__factorio-test__/init")({ "test/operations" }, { load_luassert = true })
  end
  ```

- Operations are the contract: `ping` / `help` (version fields, sorted
  capability list), `agent_status`, `respawn_agent`, `move_to`,
  `mine_entity`, `craft`, `place_entity`, `transfer_items`,
  `entity_inventory`, `configure_entity`, `get_world`, and the
  request-cache (same `id` twice returns the cached response).

## 4. Full e2e — MCP + mod over RCON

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

### CI

`e2e.yml` builds the test image once (cached), then runs `just test mod`
and `just test e2e` — both are just `docker compose` runs of the same
image, no npm or Factorio download on the runner.
