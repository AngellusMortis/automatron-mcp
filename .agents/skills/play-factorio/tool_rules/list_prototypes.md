# `list_prototypes` Rules

Discover installed base, expansion and mod prototypes by
internal-name substring. **Per-world:** results depend on game
version and mods loaded. Never hardcode counts or names.

Params: `kind` (`entity` | `item` | `recipe` |
`technology` | `tile`, default entity), `query`,
`limit` (default 100), `offset`.

Returns only `name`, `type`, `collision_box` — no
`mine_time`, no other fields. Paginate with `next_offset`.

Tested: entity totals and substring counts vary per world —
record the total you see, do not reuse it elsewhere. Use for
collision boxes and name mapping; probe mine times with
`mine_entity`.
