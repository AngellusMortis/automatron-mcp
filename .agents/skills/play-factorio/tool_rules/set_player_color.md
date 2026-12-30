# `set_player_color` Rules

`Scope: player.` **By request only** — use only when the user
explicitly asks for a new color (see `SKILL.md`).

Params: `r`, `g`, `b` — each 0 to 255.

Returns: `{color: {r, g, b}}`.

Tested: `r:38, g:38, b:38` returned the same integers.
Note: `get_player_status` reports color as 0.0–1.0 floats
(e.g. 0.149), not 0–255 — convert before comparing.
