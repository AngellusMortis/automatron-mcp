# `automatron_ping` Rules

`Scope: read.` Check the connection, game version and supported
operations. No params.

Returns: `version` (MCP/mod version), `factorio_version`,
`connected_players`, `capabilities[]` (operation names).

Use this tool to check versions and capabilities — never
hardcode them in the skill. Capability counts change when
tools are enabled/disabled in the harness, so do not record
a count here.
