# AGENTS.md

Automatron MCP: an MCP server (`mcp/`) and a Factorio 2.1 mod (`mod/src/`)
that let an MCP client play Factorio through an independent engineer
character. The server speaks stdio, the mod answers JSON over RCON.

## Names

- Package / URL friendly: `automatron-mcp`
- Path friendly: `automatron_mcp` (underscores; e.g. `mcp/src/automatron_mcp/`)
- User friendly: `Automatron MCP`

History and credits keep the old project names (`CREDITS.md`, `HISTORY.md`,
pre-0.1.6 entries in `mod/src/changelog.txt`). Everything else uses the new
names. The mod's command is `/automatron-mcp`.

## Layout

- `mcp/` — installable Python package (`mcp/src/automatron_mcp/`), Python 3.15.
- `mod/src/` — the Factorio mod (`automatron_mcp`).
- `docs/` — all documentation (global, not per-package).
- `mcp/README.md` and `mod/README.md` are stubs pointing at `docs/`.
- Root `LICENSE.md` is the only license file; do not recreate
  `mcp/LICENSE` or `mod/src/LICENSE`.

## Commands

Run from the repository root. The root `justfile` drives everything:

```sh
just install       # uv sync --project mcp --all-groups (creates mcp/.venv)
just lint          # ruff (check --fix + format) and ty (mutates files)
just lint --check  # ruff + ty, report only (CI)
just lint ruff     # ruff only
just lint ty       # ty only
just build         # uv build --project mcp, then the container image
just build mcp     # Python package only (mcp/dist/)
just build container  # ghcr.io/angellusmortis/automatron-mcp:local only
just server        # run the MCP server (extra args pass through)
just lock          # uv lock --project mcp
```

`just build` / `just build all` build both; `just build mcp` and
`just build container` build one. `just build` needs a Docker daemon; the
container build is only validated in CI. Complex inline bash (control
structures) lives in `.bin/` scripts called by the justfile; CI-only
scripts live in `.github/scripts/`.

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
- Do not publish the package to PyPI: the `Private :: Do Not Upload`
  classifier is intentional.
- `mcp/.python-version` pins 3.15; CI uses the same.

## MCP server conventions

- `mcp/src/automatron_mcp/__main__.py` is the CLI entry point only
  (`main()`: env → `Bridge`, heartbeat thread, `create_server(bridge).run()`).
  The console script is `automatron-mcp = "automatron_mcp.__main__:main"` and
  `python -m automatron_mcp` works.
- `server.py` holds the tools only. Each tool is a nested `async` function
  decorated with `@server.tool()`; the function name is the tool name, the
  docstring is the tool description, and the signature is the input schema.
- `bridge.py` is the serialized Source RCON transport and the mod's request
  protocol. A retry must reuse the same `request_id`: the mod caches
  completed requests.
- Parameter names go to the mod unchanged and must be the names the Lua
  handler reads from `p`. `locals_to_params` forwards every local, so call
  it before the function defines any other local. A signature default is
  always sent and replaces the mod's own default — use `None` to let the mod
  decide.
- The container (`mcp/Dockerfile`) only runs the MCP server over stdio; it
  is not an HTTP service.

## Mod conventions

- Lua in `mod/src/` is a future pass — do not touch it unless told to.
- The mod's console command is `/automatron-mcp`.

## Do not touch

- `mod/` Lua (future pass).
- History/credits old names (see Names above).

## Validation

```sh
just lint --check
just build mcp
```

`just build` (all) stops at the docker step without a Docker daemon — that
is expected. CI (`.github/workflows/python.yml`, `.github/workflows/container.yml`)
validates the container.
