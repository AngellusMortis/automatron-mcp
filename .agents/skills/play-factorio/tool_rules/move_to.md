# `move_to` Rules

Entities have a collision box. Use `game_reference` to find the bounding boxes
of an entity. `collision_box` is an offset, so the absolute bounding box is entity
position + offset. Calculate these for any entities along your path and at your
destination before moving. Compute the absolute box **per axis** — left and
right (and top and bottom) separately. Never replace it with
`max(|left_top|, |right_bottom|)`: boxes are asymmetric (the Spaceship is
`-8.7 … +6.9` on x), and a symmetric stand lands inside the box on the long
side.

## Stands: single-stage by default, two-stage when needed

**Stand 0.6 tiles outside the edge** of an entity, on the **near side**
(the side facing the player), and never move to an entity's center or to the
far side: reach is 2 tiles from the box edge, so 0.6 is plenty, and driving
to the far side makes the pathfinder push through the entity's own collision
box and stall.

By default, move **straight to the stand**, perpendicular to the chosen
edge. Use **two stages** only for rocks, crash-site boxes, far-side stands,
or a leg through a gap under 1.0 tile between expanded boxes:

1. Move to a clearing point at least 2 tiles past the stand on the approach
   side (e.g. for a south stand, 2+ tiles south of the box).
2. Move straight to the stand.

Never approach a south stand from the north, or an east stand from the west:
the pathfinder cuts the corner through the box and stalls on a waypoint
inside it.

**Stand on the closest side**, not always south: pick the box edge
nearest the player's previous position, so the route snakes
instead of backtracking. Precompute stand coordinates in the plan
(main agent) — subagents should not recalculate them.

Collision boxes are per-prototype/per-mod-set: `game_reference`
is cached per mod set, so re-check on a new mod set before
reusing a stand offset.

## Corridors between boxes

A 0.6-tile stand does not make a corridor passable. Before routing
between two boxes, compute the gap between their boxes expanded by
0.6 tiles on every side. If the gap is **< 1.0 tile, never route
through it** — go around the far side of both boxes. Example: the
0.54-tile gap between the Spaceship's south edge (`y = -1.5`) and
`crash-site-spaceship-wreck-big-1`'s north edge (`y = -0.96`) traps
the player; the pathfinder then stalls forever on a waypoint inside
`big-1` (`-12.5, -0.5`).

## Segment check, not just stand check

Pre-checking the stand tile with one `observe` (radius 1) is not
enough: validate the **whole straight leg** against every box
expanded by 0.6 tiles. If the leg crosses one, insert a corner
waypoint (`edge ± 0.6` on both axes) and re-check. A destination
exactly on a box edge reports `No path` — offset it 0.2 tiles
further out and retry.

## Waiting: the standard `go()` helper

`move_to` returns `running`. In a `codemode` script, wait with one
helper, never ad-hoc poll counts:

- Poll `get_action_status` up to **20 times** for a move and **12
  times** for a mine, and return only on `succeeded`. A 44-tile
  move can take more than 12 polls; a lower cap throws "stuck" on
  a move that succeeds on the next poll.
- If `progress.last_progress_tick` has not changed after **3 polls**,
  `cancel_action` and take the next side immediately — do not wait
  out the move timeout. A waypoint inside a neighbour's collision
  box stalls forever (e.g. a 0.19-tile gap between two wrecks is
  narrower than the player). `last_progress_tick` only appears inside
  `progress` on move actions; mine/craft actions return `progress: null`.
- If the action is `failed` with `No path`, the destination is on or
  inside an expanded box: offset it 0.2 tiles further out and retry.
- Never call `mine_entity` or `transfer_items` until the move is
  `succeeded`, and never run `move_to` and `mine_entity` in parallel:
  `mine_entity` checks reach immediately and fails if the move has
  not finished. Actions do not queue: a `move_to` after a
  `mine_entity` fails with "Another action is running" until the
  mine is `succeeded`. Chain `move_to` → `mine_entity` → next
  poll-free only when the route is already planned and the `go()`
  helper has returned.
