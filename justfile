# Zed activates one workspace project's venv for the whole multi-root
# workspace, so VIRTUAL_ENV can point at a sibling project when running
# recipes here. uv ignores a mismatched VIRTUAL_ENV anyway (with a warning);
# clearing it keeps recipes on the project environment regardless of the
# ambient shell.
export VIRTUAL_ENV := ""

# Install the mcp package and all dependency groups into mcp/.venv (creates
# it if needed). The lint/build recipes run uv with --no-sync to keep the
# environment exactly as this recipe synced it, so re-run this recipe after
# pulling new dependencies.
install:
    #!/usr/bin/env bash
    set -euo pipefail
    uv sync --project mcp --all-groups

# Lint the mcp package (`.bin/lint`). `just lint` / `just lint all` runs
# ruff, ty, rumdl, shellcheck, yamllint and actionlint; `just lint ruff`
# runs only ruff, `just lint ty` only ty, `just lint rumdl` only rumdl,
# `just lint shell` only shellcheck, `just lint yaml` only yamllint and
# `just lint actions` only actionlint. `just lint --check` (or
# `just lint <target> --check`) reports problems without modifying
# anything; `--ci` uses the GitHub output format (used by CI). Run
# `just install` first: --no-sync keeps the synced environment intact.
lint *ARGS:
    .bin/lint {{ ARGS }}

# Build everything (`.bin/build`): sdist + wheel into mcp/dist/, then the
# container image. `just build mcp` builds just the Python package;
# `just build container` builds just the container image. Extra args pass
# through to the build being run (e.g. `just build mcp --sdist-only`).
build *ARGS:
    .bin/build {{ ARGS }}

# Run the MCP server (extra args pass through: `just server --help`)
server *ARGS:
    uv run --project mcp --no-sync automatron-mcp {{ ARGS }}

# Recreate the mcp lockfile (mcp/uv.lock); pass --upgrade to bump versions
lock *ARGS:
    uv lock --project mcp {{ ARGS }}
