# `health` Rules

`Scope: read.` Run the mod's built-in checks (JSON round-trip,
operation registry, metrics/control operations). Read-only.
No params.

Returns: `passed`, `failed`, `total`, `factorio_version`,
`checks[]` (`name`, `passed`, `detail`).

Tested: 9 passed, 0 failed. Use when a tool misbehaves to check
the mod itself before blaming a call.
