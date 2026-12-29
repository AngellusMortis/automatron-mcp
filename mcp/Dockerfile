# syntax=docker/dockerfile:1
# Fixed base tag: never a rolling/alias tag. Python 3.15 matches
# mcp/.python-version and requires-python >=3.15.
# Build context is the repo root (see .dockerignore): hatch-vcs resolves
# the version from git tags, so .git must be in the context. The project
# is built at /src/mcp, one level below /src/.git, so hatch-vcs's
# `root = ".."` finds it.
FROM python:3.15.3-slim-trixie AS base

LABEL org.opencontainers.image.source=https://github.com/AngellusMortis/automatron-mcp

# uv from the official image, pinned to the version that produced uv.lock.
# The prod stage drops it again: only the entrypoint binary is needed.
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /usr/local/bin/uv

# Run the MCP server only (Streamable HTTP on 8000, /mcp). The server reads
# FACTORIO_RCON_* from the environment; the RCON password comes from
# FACTORIO_RCON_PASSWORD_FILE (e.g. /factorio/config/rconpw) when
# FACTORIO_RCON_PASSWORD is unset.
ENV PYTHONDONTWRITEBYTECODE=1 \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    UV_NO_CACHE=1

# Same uid/gid as the factorio user in the Factorio server container
# (factoriotools/factorio, https://github.com/factoriotools/factorio-docker): the server reads
# /factorio/config/rconpw (owned 845) from the Factorio server.
RUN useradd --uid 845 --user-group --no-create-home --shell /usr/sbin/nologin factorio

# git: setuptools-scm (via hatch-vcs) shells out to it to resolve the
# version from .git at build time.
RUN --mount=type=cache,id=apt,target=/var/cache/apt,sharing=locked \
    apt-get update -qq && apt-get install -yqq --no-install-recommends git

# Dev layer: dependencies only, no source. The source is bind-mounted at
# runtime (see compose.yml) so edits take effect without rebuilding.
FROM base AS dev

COPY .git /src/.git
WORKDIR /src/mcp
COPY mcp/pyproject.toml mcp/uv.lock mcp/README.md ./
RUN --mount=type=cache,id=uv,target=/root/.cache/uv \
    uv sync --frozen --all-groups --no-editable \
    && rm -rf /src
# Dev: the repo is bind-mounted at runtime (see compose.yml), so the
# skills live at /workspaces/automatron-mcp/.agents/skills.
ENV MCP_SKILLS_DIR=/workspaces/automatron-mcp/.agents/skills
WORKDIR /workspaces/automatron-mcp
USER 845:845
ENV PYTHONPATH=/workspaces/automatron-mcp/mcp/src
# The venv Python, not the system one: the dependencies live in /opt/venv
CMD ["/opt/venv/bin/python", "-m", "automatron_mcp", "mcp"]

# Prod layer: the locked, non-editable package baked into /opt/venv.
FROM base AS prod

COPY .git /src/.git
WORKDIR /src/mcp
COPY mcp/pyproject.toml mcp/uv.lock mcp/README.md ./
COPY mcp/src/automatron_mcp src/automatron_mcp
RUN --mount=type=cache,id=uv,target=/root/.cache/uv \
    uv sync --frozen --no-dev --no-editable \
    && rm -rf /src

# Prod: bake the skills into a fixed location and point the server at it.
COPY .agents/skills /opt/skills
ENV MCP_SKILLS_DIR=/opt/skills

USER 845:845
EXPOSE 8000
CMD ["/opt/venv/bin/automatron", "mcp"]
