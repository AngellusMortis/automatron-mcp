# History

## Automatron MCP

### 2026-12-25

- Imported the Factorio MCP mod 0.1.5 from its Mod Portal release (`factorio_mcp_0.1.5.zip`) into `mod/src/` and renamed it to `automatron_mcp` 0.1.6.
- Imported the MCP server of Factorio LLM Use 0.1.1 from upstream commit `7a02d81af4fd354f4bf577f76703b4d3dbbecb0a` into `mcp/` and renamed it to `automatron-mcp` 0.1.2, with the four tools of the mod fork added to `server.py`: `inspect_flow`, `respawn_agent`, `preflight_action` and `request_camera_shot`.

## Mod

These entries are the mod's own changelog, copied from `mod/src/changelog.txt`.

### 0.1.5 (2026-11-21)

Features:

- Inspect one entity's belt lanes, underground partner and live fluid-port connections on demand. Follow connected endpoints by unit number; a stale ID is not silently replaced by a different entity.
- Detailed inventory rows include the engine's aliases for each real slot, so a driver need not guess an index from a version string.
- Preview a specific placement or chest pickup without moving or spending items. Walk status now reports waypoint progress and why a walk failed.
- Work and Detail PNGs include Alt-mode icons by default. Override show_entity_info per shot without changing the player's view.

Changes:

- Use factorio_mcp for the bridge, CLI and camera command. Older wire protocol names still address the same engineer.

### 0.1.4 (2026-11-21)

Bugfixes:

- Fix outdated dependencies requirement.

### 0.1.3 (2026-11-22)

Changes:

- Removed the standalone camera shutter command. Use the request_camera_shot MCP tool; the player panel and camera permissions are unchanged.

### 0.1.2 (2026-11-21)

Features:

- Added an optional engineer follow camera with preset zoom, client-only PNGs and explicit remote-shot consent. Open it with /llm-use camera.

Bugfixes:

- Recover the independent engineer after death, without duplicating its inventory or interrupting human players. From Antaguana/factorio-llm-use

### 0.1.1 (2026-11-04)

Info:

- Fork from Tsyklop/factorio-llm-use
