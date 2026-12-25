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

# Lint and autoformat the mcp package (mutates files). Run `just install`
# first: --no-sync keeps the synced environment intact.
lint:
    uv run --project mcp --no-sync ruff check --fix .
    uv run --project mcp --no-sync ruff format .

# Report problems without modifying anything (used by CI).
# Run `just install` first: --no-sync keeps the synced environment intact.
lint-check:
    uv run --project mcp --no-sync ruff check .
    uv run --project mcp --no-sync ruff format --check .

# Build the sdist and wheel of the mcp package into mcp/dist/
build *ARGS:
    uv build --project mcp {{ ARGS }}

# Run the MCP server (extra args pass through: `just server --help`)
server *ARGS:
    uv run --project mcp --no-sync automatron-mcp {{ ARGS }}

# Recreate the mcp lockfile (mcp/uv.lock); pass --upgrade to bump versions
lock *ARGS:
    uv lock --project mcp {{ ARGS }}
