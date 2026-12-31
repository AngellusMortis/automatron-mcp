# `game_reference` Rules

`Scope: read.` The game's own prototype data for the loaded mod
set, cached per mod set. Prefer it over `list_prototypes` and
`list_recipes` — it is a superset.

Params: `kind` (default `entity`), `query` (substring of
internal name only), `limit` (default 100), `offset`.

Kinds: `entity`, `item`, `recipe`, `technology`, `tile`,
`fluid`. Unknown kind errors ("Unknown kind"). Omit `kind`
and it defaults to `entity`.

Returns `entries[]` — one flat shape, most fields `null` for
other kinds: `name`, `type`, `collision_box`, `mine_time`
(seconds), `minable`, `minable_results` (item + count),
`crafting_speed`, `module_slots`, `pollution`,
`energy_source`, `stack_size`, `place_result`,
`ingredients`, `products`, `energy`, `categories`,
`cost`, `prerequisites`, `unlocks`, `base_temperature`,
`heat_capacity`, plus `total` / `next_offset`.

Use for: mine time, yield, collision box, `minable` (and
`minable_results` — e.g. a tree gives wood, a rock gives stone),
stack size, recipe ingredients/products/energy, technology cost
and unlocks. `mine_time` is raw prototype seconds, **not**
effective ticks: effective ticks depend on the character's
mining speed (research-dependent, not yet exposed by
`get_player_status`). Calibrate once per surface/research
state — see `task_optimizations/bulk_mine.md`.

Tested: `tree-02-red` → `mine_time: 0.55`, `minable: true`,
`minable_results: [{name: wood, count: 4}]`; `iron-ore` →
`stack_size: 50`; `steam-power` → unlocks pipe, boiler,
steam-engine. Per-world: results depend on game version and
mods loaded. Never hardcode counts.

Note: `game_reference` has no localized-name field — use
`name_mapping.md` + `observe` to confirm a name actually
spawns. `query: "iron-plate"` with `kind: recipe` also
matches `iron-plate-recycling` — paginate/filter by name.
