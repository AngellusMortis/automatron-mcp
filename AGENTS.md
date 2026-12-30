# AGENTS.md

Automatron MCP: an MCP server (`mcp/`) and a Factorio 2.1 mod (`mod/src/`)
that let an MCP client play Factorio through an independent engineer
character. The server speaks Streamable HTTP, the mod answers JSON over RCON.

## Names

- Package / URL friendly: `automatron-mcp`
- Path friendly: `automatron_mcp` (underscores; e.g. `mcp/src/automatron_mcp/`)
- User friendly: `Automatron MCP`

History and credits keep the old project names (`CREDITS.md`, pre-0.1.6
entries in `mod/src/changelog.txt`). Everything else uses the new names.
The mod's command is `/mcp`.

## Layout

- `mcp/` — installable Python package (`mcp/src/automatron_mcp/`), Python 3.15.
- `mod/src/` — the Factorio mod (`automatron_mcp`).
- `test/` — the standalone FactorioTest container (see Test harness
  conventions below).
- `docs/` — all documentation (global, not per-package).
- `mcp/README.md` and `mod/README.md` are stubs pointing at `docs/`.
- Root `LICENSE.md` is the only license file; do not recreate
  `mcp/LICENSE` or `mod/src/LICENSE`.

## Agent scratch space

- `.scratch/` at the repo root is the only place for throwaway agent
  experiments (uv probes, ad-hoc scripts, temp files). It is gitignored.
  Clean it before starting a new task or thread, and at the end of a
  task: `rm -rf .scratch/*`.
- Never put scratch files in `.cache/` or `site/`: zensical owns them
  (`.cache/mkdocstrings.json` cache, `site/` build output).
- The uv global cache is `~/.cache/uv` and the uv tool dir is
  `~/.local/share/uv`; both are in `agent.sandbox_permissions.write_paths`
  in the global and project Zed settings, so `uv run`/`uvx` may write
  there without approval prompts. Do not redirect them into the repo.

## Commands

Run from the repository root. The root `justfile` drives everything:

```sh
just install       # uv sync --project mcp --all-groups (creates mcp/.venv)
just lint          # ruff + ty + rumdl + shellcheck + yamllint + actionlint + emmylua_check (mutates files)
just lint --check  # same, report only (CI)
just lint python   # ruff + ty (docs, shell, yml, lua likewise)
just test mcp      # MCP unit tests (mcp/tests, no Factorio)
just test mod      # FactorioTest headless in the test container
just build         # package + mod zip + container image
just build mcp     # Python package only (mcp/dist/)
just build mod     # mod zip only (mod/dist/)
just build container  # ghcr.io/angellusmortis/automatron-mcp:local only
just build docs     # production docs site only (site/)
just docs           # serve the docs site with live reload
just lint docs      # build the docs site and check its internal links
just mcp        # run the MCP server (extra args pass through)
just server     # run a Factorio server with the mod active (compose)
just scope      # enable/disable a scope setting on the running server
just lock          # uv lock --project mcp
just diagrams      # re-render docs/diagrams/*.mmd to PNG
```

`just build` / `just build all` build the package, the mod and the image (not
the docs site); `just build mcp`, `just build mod`, `just build docs` and
`just build container` build one. `just build` needs a Docker daemon; the
container build is only validated in CI. Complex inline bash (control
structures) lives in `.bin/` scripts called by the justfile; CI-only
scripts live in `.github/scripts/`. `CONTRIBUTING.md` is the human-facing
version of these commands.

## Python conventions

- Ruff config lives in `mcp/pyproject.toml`: line-length 88, `target-version`
  `py315`, `select = ["ALL"]`, `preview` on with `explicit-preview-rules`,
  NumPy docstrings (`pydocstyle` convention `numpy` + `pydoclint`), mccabe 10,
  and `max-args` / `max-positional-args` / `max-statements` raised to fit the
  widest tool signature and function body.
- `ty` config is also in `mcp/pyproject.toml` (`[tool.ty.*]`): every rule is an
  error, the environment is `mcp/.venv`. Run `just install` before `just lint ty`.
- Python 3.15 idioms only: `except OSError, RuntimeError:` (comma form),
  `str | None`, no `typing.Optional`.
- No nested relative imports: `lazy from ..tools.agent import conversation`
  is not allowed. Import the top-level package first (`from ..tools import agent`)
  and reference `agent.conversation`, or use an absolute import.
- Do not publish the package to PyPI: the `Private :: Do Not Upload`
  classifier is intentional.
- `mcp/.python-version` pins 3.15; CI uses the same.

## MCP server conventions

- `mcp/src/automatron_mcp/__main__.py` is the CLI entry point only: it delegates to the
  Cyclopts app in the `cli/` package (`cli/__init__.py`, with the `executor` and `probe`
  subcommands in `cli/executor.py` and `cli/probe.py`). The root command `automatron`
  shows help; `automatron mcp` runs the server (env → `Bridge`, `configure(bridge)` then
  `server.run()` with a heartbeat task on the event loop), `automatron executor` is the
  manual conversation executor and `automatron probe` probes the server. The console
  script is `automatron = "automatron_mcp.__main__:app"` and `python -m automatron_mcp`
  works.
- `server.py` owns the module-level `MCPServer` (`server`) and `configure(bridge)`;
  tools live in the `tools/` package, grouped by what each tool needs: `read`
  (read game information without the AI engineer and without mutating save
  state), `write` (modify save state directly, not through the AI engineer),
  `player` (act through the AI engineer, as a normal player would), and `admin`
  (things a normal player cannot do or that disable achievements). `player`
  tools are subdivided under
  `tools/player/` (`state`, `actions`, `interaction`). Each tool is a
  module-level `async` function decorated with `@server.tool()`; the function name is
  the tool name, the docstring is the tool description, and the signature is the input
  schema. `server.py` also holds the shared `invoke`, `invoke_lua` and
  `locals_to_params` helpers.
- `bridge.py` is the serialized Source RCON transport and the mod's request
  protocol. A retry must reuse the same `request_id`: the mod caches
  completed requests.
- Parameter names go to the mod unchanged and must be the names the Lua
  handler reads from `p`. `locals_to_params` forwards every local, so call
  it before the function defines any other local. A signature default is
  always sent and replaces the mod's own default — use `None` to let the mod
  decide.
- The container (`mcp/Dockerfile`) runs the MCP server over Streamable
  HTTP on port 8000 (`/mcp`, `stateless_http=True`); `compose.yml` publishes
  it. `MCP_TRANSPORT` selects the SDK transport (`http` default,
  `stdio` for the SDK's stdio transport); everything else defaults to
  HTTP. It has `dev` and `prod` stages: `prod` bakes the
  the locked, non-editable package into `/opt/venv`; `dev` installs only the
  dependencies and bind-mounts the source at runtime (see `compose.yml` at the
  repo root). `just build container` and CI build `prod`; CI also builds
  `dev` but only ever pushes `prod`, and only on a tag. The MCP container
  workflow is `.github/workflows/container-mcp.yml`; the test container
  workflow is `.github/workflows/container-test.yml`.

## Mod conventions

- The mod is the Lua at `mod/src/` plus `info.json` and `changelog.txt`.
  `.releaserc` (semantic-release) and `mod/src/.gitattributes` (release zip)
  live there too, because `semantic-release-factorio` resolves `./info.json`
  and `./changelog.txt` from its working directory. Run it from `mod/src/`.
- Release is `just build mod` (zip) and `.github/workflows/release-mod.yml`
  (semantic-release, currently disabled with `paths-ignore: ["*"]`).
- `mod/src/changelog.txt` and `info.json`'s `version` are generated by
  semantic-release ONLY (`mod/src/.release.js` and
  `semantic-release-factorio` plus `@semantic-release/git`). Never edit
  them by hand, and never add a `Version:` entry for a release that has
  not happened yet — the last `mod-v*` tag is the truth, not the working
  tree.
- Same for `mcp/CHANGELOG.md` and `test/CHANGELOG.md`: generated by
  semantic-release (`@semantic-release/changelog` + `@semantic-release/git`
  in `mcp/.releaserc` / `test/.releaserc`). Never hand-edit them, never
  write an `[Unreleased]` or future-version section, and never append
  release notes manually — the last `mcp-v*` / `test-v*` tag is the truth,
  not the working tree. `docs/mcp/changelog.md` and `docs/test/changelog.md`
  are only `--8<--` includes of those files.
- Lua is typed and linted with EmmyLua (`.luarc.json` at the repo root);
  `just lint lua` runs `emmylua_check` plus a 120-character line check.
  The Factorio type defs in `mod/emmylua/` are gitignored and generated
  on demand by `.bin/lua-bundle` (FMTK, `fmtk docs --online`) from the
  version pinned in `mod/.factorio-version`; `just install` and
  `just lint lua` regenerate them when missing or stale.
- The mod's console command is `/mcp`.

## Adding a tool/operation

A new operation/tool touches every layer; missing one breaks CI or leaves
stale counts. Update all of:

- `mod/src/tools/{read,write,player}/*.lua` — the operation handler,
  grouped like `mcp/src/automatron_mcp/tools/` (`read` = read-only,
  `write` = mutate save state directly, `player` = act through the AI
  engineer). Shared engine code with no handlers lives in `mod/src/lib/`.
- `mod/src/control.lua` — register the operation; install it in
  `mod/test/coverage.lua` if it needs coverage setup.
- `mcp/src/automatron_mcp/tools/<group>/<module>.py` (or `tools/player/...` for
  player tools) — the `@server.tool()` wrapper.
- `mod/test/test_*.lua` — the mod tests, registered in `mod/test/main.lua`.
- `mcp/tests/tools/<group>/test_<module>.py` (mirroring `tools/`) — the Python unit
  tests; server-level wrapping stays in `mcp/tests/test_server.py`.
- `mcp/tests/integration/test_ping.py` — `TOOL_COUNT` (CI fails if stale).
- Tool counts and docs: `README.md`, `docs/mcp/index.md`, and
  `docs/mcp/tools.md` (index row + per-tool section).

## README (keep it short, keep it current)

`README.md` is the GitHub landing page and the docs home (`docs/index.md`
includes it). It is **not** comprehensive: short description, How It Works
(with the diagram and a link to the MCP setup docs), What It Does, and a
Credits link to `CREDITS.md`. Never put setup requirements or install
instructions in it — those live in the MCP setup docs and the Factorio Mod
Portal.

Every feature change updates it in the same commit: new tools, operations,
metrics, control or health features land a bullet in **What It Does**, a
tool-count bump when one changes, and a sentence under **How It Works** only
when the mechanism itself changes. If a feature has no README-visible
consequence, say so in the commit body rather than inventing one.

The README must show how the tag line "watch your factory, or let AI run
it" is true: **Watching** (read tools report the world; nothing mutates the
save) and **Playing** (the AI engineer acts with real mechanics). Do not
quote the tag line itself. Setup, configuration and install instructions
belong in the MCP setup docs and the Factorio Mod Portal, never here.

Then run: `just lint --check`, `just test mcp`, `just test mod`,
`just test e2e --ci`, `just lint docs`.

## Docs: no Lua public interface

There is no Lua public interface for the mod. The only interfaces are the
`/mcp` console command and the operations it runs. Never document Lua
internals (`lib/`, `tools/`, `control.lua`, `storage` shape) in `docs/`.
Document behaviour, commands and operations only: `docs/mod/api.md` lists
operations, `docs/mod/index.md` describes what the mod does, and
`docs/mcp/tools.md` describes each tool. Every new feature updates these
three in the same commit; if a feature has no docs-visible consequence,
say so in the commit body.

## Manual testing (`docs/manual-testing.md`)

`docs/manual-testing.md` lists the test coverage gaps that need a human
at a Factorio client (GUI panels, console commands, the executor loop)
and a test plan for each feature. Keep it in the same commit as any
change that touches one of those features: add the gap and a test plan
when a feature lands, and update them when its behaviour changes.

After any change that touches a feature listed there, alert the user
in the final message and name the feature(s) they need to manually
test. Do not assume the automated suites covered it.

## Test harness conventions

- `test/` is completely standalone: it must know nothing about this
  repo. No reference to `automatron` (including the image name), `mcp/`,
  `mod/src/`, `just`, `justfile`, `.bin/`, `docs/`, or `plans/` in
  `test/Dockerfile`, `test/factorio-test-runner`, `test/.dockerignore`,
  or `docs/test/`. The published image is
  `ghcr.io/angellusmortis/factorio-test`, never `automatron-mcp-test`.
  The Dockerfile's build context is `test/` itself (`COPY
factorio-test-runner`, not `COPY test/factorio-test-runner`), with a
  `test/.dockerignore` next to it. Other parts of the repo may reference
  `test/`; `test/` never references them back.
- `docs/test/` documents the harness only, as if it were its own repo:
  no `just` recipes, no root `compose.yml`. A compose example must be
  a complete, self-contained compose file inside the docs, not a
  pointer at a file elsewhere.
- The harness is a wrapper for FactorioTest only: Factorio, Node,
  `factorio-test-cli`, the `factorio-test` mod. No Python/uv in the
  image — Python tests run on the host. RCON is opt-in (`RCON=true` in
  the `server` mode). The runner links every entry under `/mods` into
  the destination mods folder; the mod under test is the first entry
  unless a path is passed explicitly.
- Comments in `test/` and `docs/test/` are present-tense, current
  state only, one line, lowercase, no trailing period, why not what.
  No design background, no instructions, no "standalone" repetition,
  no "nothing else baked in" callouts, and never reference `plans/`
  or "step N" — plans do not persist.
- `just server` is the Factorio server; `just mcp` is the MCP server.
  There is a single root `compose.yml`: the `test` service is under
  `profiles: ["test"]`, the `server` service under
  `profiles: ["server"]`, so a bare `docker compose up` starts
  neither.

## Style guide

Abbreviated from the global style guide; repo lint config wins over it.
Indent 4 spaces (2 in YAML), no tabs. Comments say
_why_, not what: lowercase, one line, no trailing period, no banners.

- **Python:** modern syntax only (`X | None`, `list[str]`); annotate every
  parameter and return; NumPy docstrings; keyword-only options after `*`;
  early returns and private `_name` helpers; `pathlib.Path` over `os.path`;
  suppressions carry a code (`# type: ignore[ty:rule]`, `# noqa: CODE`).
- **Lua:** double quotes, no semicolons, spaces around `=` and every binary
  operator; `require("a.b")` with parentheses; camelCase functions, PascalCase
  classes, `UPPER_SNAKE` constants; explicit `== nil` checks and guard clauses.
  Modules (`lib/*`, `tools/*`) never use a `local M = {}` / `local C = {}`
  table: every function is `local function name(...)`, and all exports live
  in a single `return { name = name, ... }` block at the end of the file
  (tool modules export `operations = operations`). `control.lua`, `data.lua`
  and `settings.lua` are not modules and are exempt.
- **Shell:** `#!/usr/bin/env bash`; three explicit strict-mode lines
  (`set -o errexit` / `pipefail` / `nounset`, never `set -euo pipefail`);
  `function name() {`; `[[ ]]` with `==`; brace and quote variables
  (`"${VAR}"`); full `if ...; then ... fi` blocks, no short-circuit
  conditionals. Scripts follow: header comment → strict mode → script-level
  vars → `usage` → `parse_args` → helpers → `main` → `main "$@"`.

## Zed context server (Zed only)

- The `automatron-mcp` context server is configured out of the box in
  `.zed/settings.json`, so the `automatron-mcp` tools (prefixed, e.g.
  `automatron_ping`) should be visible by default if the MCP server is
  running. The UI shows no indication whether the servers are working.
- If the user asks to use the MCP tools and they are _not_ visible, STOP
  and immediately inform the user. They must make sure the MCP server is
  running via docker compose or `just mcp`, then go to the settings for
  the agent thread (… in the top corner) and "Reload Agent".
- "Test" or "use" a tool (e.g. ping, `move_to`) means use the MCP tool
  directly from the tool list. Never shell, `docker`, or `just` to test
  it, and never restart the containers: the MCP and server are already
  running, and restarting them kills the user's process.

## Validation

```sh
just lint --check
just build mcp
just build mod
```

`just build` (all) stops at the docker step without a Docker daemon — that
is expected. CI (`.github/workflows/python.yml`,
`.github/workflows/container-mcp.yml`, `.github/workflows/container-test.yml`)
validates the containers.
