# `rename_agent` Rules

`Scope: player.` **By request only** — use only when the user
explicitly asks for a new name (see `SKILL.md`).

Params: `name` (string).

Returns: `{name}`.

Tested: renaming to the current name `Automatron` returned
`{"name":"Automatron"}`. `get_agent_status` then showed
`name_tag: "Automatron"`. Never rename on a guess.
