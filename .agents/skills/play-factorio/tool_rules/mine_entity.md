# `mine_entity` Rules

Both "Inventory" and "Fixed Reach" limitations apply to this tool. You can only mine
entities within your reach and mining entities will likely cause them to go into your
inventory.

When calling `mine_entity`, the call itself is async. Your player will be locked mining
until the entity is mined or there was an error. Entities that you are mining have
predictable time it takes to mine. The formula is `mine time / mining speed` (let's call
this `ttm`, time-to-mine). So you can use this to deterministically know how long it
will take to mine an entity. Set `timeout_seconds: ttm + 30` and chain poll-free
(`move_to` → `mine_entity` → next): tool-call latency already covers the mine. Poll
`get_action_status` only when probing a new name or on a failure. If still `running`
past `ttm + 2`, `cancel_action` and re-scan.

**`mine_entity` does not walk.** It fails with `Target is outside
interaction reach` unless the player is already within 2 tiles of
the box edge. Always `move_to` first, sequentially — a parallel
`move_to` + `mine_entity` block fails (mine checks reach before
the move finishes). Chain mine-only steps where the previous stand
is within 1.2 tiles of the next entity's centre.

You can find the mine time for an entity in its prototype. If you are doing bulk mining
operations, load `mine_times.md` (workspace directory) — do not re-probe entities
already tabulated. Record yield (items per mine) there too: bulk deposit decisions
estimate from it. Mine times and yields are per-surface/per-planet — re-probe on a new
planet.

Here is a list of entities you must **NEVER** destroy, if the user wants them removed,
they will delete them:

- `crash-site-spaceship`
- `crash-site-spaceship-wreck-big-{1,2}`
- `crash-site-spaceship-wreck-medium-{1,2,3}`
- `crash-site-spaceship-wreck-small-{1,2,3,4,5,6}`
- any entity that are `simple-entity-with-owner`
- any entity with a `resource` type <- you may `mine_entity` these if explicitly told to
- any entity with a `corpse` type (e.g. `tree-ash-stump`) — not mineable by
  `mine_entity`: mining runs until the action timeout and never finishes. Leave corpses;
  they decay on their own.
- any entity with a `fish` type (`fish`) — never mine. Do not move across water tiles
  either; stand on land only.
