# Zed activates one workspace project's venv for the whole multi-root
# workspace, so VIRTUAL_ENV can point at a sibling project when running
# recipes here. uv ignores a mismatched VIRTUAL_ENV anyway (with a warning);
# clearing it keeps recipes on the project environment regardless of the
# ambient shell.
export VIRTUAL_ENV := ""

# Install the mcp package and all dependency groups into mcp/.venv (creates
# it if needed), and generate the EmmyLua Factorio bundle (mod/emmylua/)
# if it is missing or stale. The lint/build recipes run uv with --no-sync
# to keep the environment exactly as this recipe synced it, so re-run this
# recipe after pulling new dependencies.
install:
    #!/usr/bin/env bash
    set -euo pipefail
    uv sync --project mcp --all-groups
    .bin/lua-bundle

# Lint the mcp package (`.bin/lint`). Targets are per language:
# `just lint python` (ruff, ty), `just lint docs` (rumdl + site build and
# link check), `just lint shell` (shellcheck), `just lint yml`
# (yamllint, actionlint), `just lint lua` (emmylua_check), and
# `just lint` / `just lint all` runs everything. `just lint --check`
# (or `just lint <target> --check`) reports problems without modifying
# anything; `--ci` uses the GitHub output format (used by CI). Run
# `just install` first: --no-sync keeps the synced environment intact.
lint *ARGS:
    .bin/lint {{ ARGS }}

# Build everything (`.bin/build`): sdist + wheel into mcp/dist/, the mod
# zip into mod/dist/, then the container image. `just build mcp` builds just
# the Python package, `just build mod` just the mod zip, `just build docs`
# just the production docs site (site/), and `just build container` just
# the container image (the `prod` target). `just build` / `just build all`
# build the package, the mod and the image (not the docs site, which CI
# builds and publishes on its own). Extra args pass through to the build
# being run (e.g. `just build mcp --sdist-only`).
build *ARGS:
    .bin/build {{ ARGS }}

# Build and run the dev container (compose.yml at the repo root): the `dev`
# target, with the source bind-mounted in. Extra args pass through to
# docker compose (e.g. `just compose up`)
compose *ARGS:
    docker compose {{ ARGS }}

# Run tests. `just test mcp` runs the pure-Python MCP unit tests
# (mcp/tests, no Factorio); `just test mod` runs the FactorioTest
# tier in the test container (test/Dockerfile);
# `just test` runs every test target. `--coverage` runs under coverage
# and emits coverage.xml (no threshold is enforced). `--ci` drops
# pytest-rich for plain output; `--no-rich` does the same locally.
test *ARGS:
    .bin/test {{ ARGS }}

# Run every test target under coverage and print the reports
# (Python: coverage.py; Lua: operation-level hits from mod/test/coverage.lua).
coverage:
    .bin/test all --coverage

# Run the MCP server (extra args pass through: `just mcp --help`)
mcp *ARGS:
    uv run --project mcp --no-sync automatron-mcp {{ ARGS }}

# Run a Factorio server with the mod active (the `server` service in
# compose.yml, RCON on 27015). Extra args pass through to docker compose
# (e.g. `just server up -d`). the save persists in .runtime/server.
server *ARGS:
    docker compose --profile server {{ ARGS }}

# wipe the persisted server save so the next `just server up` starts fresh
wipe-save:
    docker stop automatron-mcp-server-1 >/dev/null 2>&1 || true
    rm -rf .runtime/server
    mkdir -p .runtime/server

# Recreate lockfiles: mcp/uv.lock (pass --upgrade to bump versions) and
# .github/workflows/actions.lock (gh actions-lock)
lock *ARGS:
    uv lock --project mcp {{ ARGS }}
    gh actions-lock

# Render docs/diagrams/*.mmd to PNG (`.bin/render-diagram`, PIL only)
diagrams:
    .bin/render-diagram

# Run the FMTK CLI (`.bin/fmtk`): clones and builds justarandomgeek's
# vscode-factoriomod-debug into .cache/fmtk on first use, then runs its
# fmtk-cli.js. Extra args pass through: `just fmtk docs --help`
fmtk *ARGS:
    .bin/fmtk {{ ARGS }}

# Serve the docs site with live reload (extra args pass through:
# `just docs --port 8000`). zensical and mkdocstrings run in an isolated
# uvx environment on Python 3.15; mkdocstrings reads the sources from
# mcp/src (paths option), not a wheel.
docs *ARGS:
    uvx --python 3.15 --from zensical --with mkdocstrings --with mkdocstrings-python zensical serve {{ ARGS }}

# Generate the EmmyLua Factorio library bundle (mod/emmylua/) from the
# online Factorio Lua API (lua-api.factorio.com) if it is missing or stale.
# Used by EmmyLua LS and `just lint lua` (emmylua_check). The version is
# pinned in mod/.factorio-version; pass one to override it, and --force to
# regenerate even when the bundle is current:
# `just lua-bundle 2.1.10 --force`
lua-bundle *ARGS:
    .bin/lua-bundle {{ ARGS }}
