# `automatron_ping` Rules

`Scope: read.` Check the connection, game version and supported
operations. No params.

Returns: `version` (MCP/mod version), `factorio_version`,
`connected_players`, `capabilities[]` (operation names).

Tested: version `0.4.0`, Factorio `2.1.28`, 1 connected player,
59 capabilities. Versions are per-install — do not hardcode them
in the skill; use this tool to check, not memory.
