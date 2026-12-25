# Automatron MCP (automatron_mcp)

Source snapshot of the Factorio MCP bridge (`automatron_mcp`): the Lua mod and
the Python MCP server. Ripped from the published artifacts, not upstream git history.

## Layout

Internal source names still use the original `factorio_mcp` / `factorio_llm_use`
identifiers; renaming them is future work.

- `mod/factorio_mcp/` — Lua mod source (from the Factorio Mod Portal ZIP
  `factorio_mcp_0.1.5.zip`, sha1 `1b8093db2541c840dd3481ac67c7644c515360bc`).
  `factorio_mcp` 0.1.5 by Eisai is a fork of `Tsyklop/factorio-llm-use` 0.1.1.
- `mcp/` — Python MCP server (`src/factorio_llm_use/`), from
  `Tsyklop/factorio-llm-use` commit `7a02d81af4fd354f4bf577f76703b4d3dbbecb0a`
  with the `mcp` additions from the mod fork applied (`inspect_flow`,
  `respawn_agent`, `preflight_action`, `request_camera_shot` in `server.py`).
  `pyproject.toml` and `uv.lock` are the upstream pinned at that commit.

## How it works

The Lua mod runs inside Factorio and exposes an RCON-callable remote interface
(`remote.call('factorio_mcp', ...)`) plus a persistent independent AI engineer
character. The Python MCP server talks to the game over RCON and exposes the
tools to an MCP client. Both sides must match versions (Factorio 2.1, mod 0.1.5).
