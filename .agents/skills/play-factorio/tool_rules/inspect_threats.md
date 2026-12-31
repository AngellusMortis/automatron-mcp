# `inspect_threats` Rules

`Scope: read.` Enemy nests, worms and demolishers, nearest
first.

Params: `position` (default spawn area centre), `radius`
(default 64), `limit` (default 20), `surface` (default
nauvis — do not hardcode).

All `inspect_*` tools share one envelope — read only your
keys, ignore the rest (most are empty). Here: `total`
(count), `counts[]` (`name`, `count`), `nearest[]`
(`name`, `type`, `position` + `[gps]`, `distance`,
compass `direction`, `pollution`).

Use before entering unknown areas: set `radius` to cover
the area plus a 64-tile margin. Tested: radius 400 from
spawn found 13 threats (8 spitter-spawner, 3 small-worm-turret,
2 biter-spawner), nearest 319.5 tiles east; radius 64 found
none. An empty result only proves the scanned radius.
