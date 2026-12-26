# syntax=docker/dockerfile:1
# Fixed base tag: never a rolling/alias tag. Python 3.15 matches
# mcp/.python-version and requires-python >=3.15.
FROM python:3.15.3-slim-trixie

# Run the MCP server only (stdio transport, no HTTP layer). The server reads
# FACTORIO_RCON_* from the environment; the RCON password comes from
# FACTORIO_RCON_PASSWORD_FILE (e.g. /factorio/config/rconpw) when
# FACTORIO_RCON_PASSWORD is unset.
ENV PYTHONDONTWRITEBYTECODE=1 \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    UV_NO_CACHE=1

# Same uid/gid as the upstream Factorio image's factorio user: the server
# reads /factorio/config/rconpw (owned 845) from the factorio-data PVC.
RUN useradd --uid 845 --user-group --no-create-home --shell /usr/sbin/nologin factorio

WORKDIR /src
COPY pyproject.toml uv.lock README.md ./
COPY src/automatron_mcp src/automatron_mcp

# Locked runtime environment into /opt/venv. uv is pinned to the version
# that produced uv.lock; hatch-vcs needs the git history for the version,
# so the build context includes .git (see .dockerignore).
RUN pip install --no-cache-dir "uv==0.14.0" \
    && uv sync --frozen --no-dev --no-editable \
    && rm -rf /src

USER 845:845
ENTRYPOINT ["/opt/venv/bin/automatron-mcp"]
