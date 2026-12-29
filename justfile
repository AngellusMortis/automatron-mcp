# zed activates one workspace project's venv for the whole multi-root workspace, so VIRTUAL_ENV can point at a sibling project; clearing it keeps recipes on the project environment
export VIRTUAL_ENV := ""

# sync mcp/.venv and the EmmyLua bundle
install:
    #!/usr/bin/env bash
    set -euo pipefail
    uv sync --project mcp --all-groups
    .bin/lua-bundle

# lint: python, docs, shell, yml, lua, or all
lint *ARGS:
    .bin/lint {{ ARGS }}

# build: mcp, mod, docs, container, or all
build *ARGS:
    .bin/build {{ ARGS }}

# run the dev container (compose.yml)
compose *ARGS:
    docker compose {{ ARGS }}

# run tests: mcp, mod, e2e, or all
test *ARGS:
    .bin/test {{ ARGS }}

# run every test target under coverage
coverage:
    .bin/test all --coverage

# run the MCP server (automatron mcp)
# Local dev default: the same test123 token compose.yml sets, so the
# server starts with auth on and the client commands match it.
mcp *ARGS:
    MCP_AUTH_TOKEN="${MCP_AUTH_TOKEN:-test123}" MCP_SKILLS_DIR="${MCP_SKILLS_DIR:-$PWD/.agents/skills}" uv run --project mcp --no-sync automatron mcp {{ ARGS }}

# run the manual conversation executor (poll/claim/reply as an agent)
executor *ARGS:
    uv run --project mcp --no-sync automatron executor {{ ARGS }}

# probe the running MCP server (initialize, tools/list, health, ping)
probe *ARGS:
    uv run --project mcp --no-sync automatron probe {{ ARGS }}

# run the manual camera tester (request_camera_shot over MCP)
camera *ARGS:
    uv run --project mcp --no-sync automatron camera {{ ARGS }}

# run a Factorio server with the mod active
server *ARGS:
    docker compose --profile server {{ ARGS }}

# enable or disable one scope setting on the running server (just server)
# usage: just scope <admin|player|write|agent> <on|off>
scope SCOPE STATE:
    .bin/scope {{ SCOPE }} {{ STATE }}

# wipe the persisted server save
wipe-save:
    docker stop automatron-mcp-server-1 >/dev/null 2>&1 || true
    rm -rf .runtime/server
    mkdir -p .runtime/server

# recreate lockfiles: mcp/uv.lock and actions.lock
lock *ARGS:
    uv lock --project mcp {{ ARGS }}
    gh actions-lock

# render docs/diagrams/*.mmd to PNG
diagrams:
    .bin/render-diagram

# run the FMTK CLI
fmtk *ARGS:
    .bin/fmtk {{ ARGS }}

# serve the docs site with live reload (port 8001: 8000 is the MCP server)
docs *ARGS:
    uvx --python 3.15 --from zensical --with mkdocstrings --with mkdocstrings-python zensical serve --dev-addr localhost:8001 {{ ARGS }}

# regenerate the EmmyLua bundle
lua-bundle *ARGS:
    .bin/lua-bundle {{ ARGS }}
