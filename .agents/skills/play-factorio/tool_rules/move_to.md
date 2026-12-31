# `move_to` Rules

Entities have a collision box. Use `game_reference` to find the bounding boxes
of an entity. `collision_box` is an offset, so the absolute bounding box is entity
position + offset. Calculate these for any entities along your path and at your
destination before moving. **Stand 0.6 tiles outside the edge** of an entity, on
the **near side** (the side facing the player), and never move to an entity's
center or to the far side: reach is 2 tiles from the box edge, so 0.6 is
plenty, and driving to the far side makes the pathfinder push through the
entity's own collision box and stall. Pre-check the stand tile with one
`observe` (radius 1) before moving; if another entity's box covers it,
try the next side.

**Stand on the closest side**, not always south: pick the box edge
nearest the player's previous position, so the route snakes
instead of backtracking. Precompute stand coordinates in the plan
(main agent) — subagents should not recalculate them.

Collision boxes are per-prototype/per-mod-set: `game_reference`
is cached per mod set, so re-check on a new mod set before
reusing a stand offset.

To ensure you do not get stuck while navigating, `move_to` returns `running`, then you
poll `get_action_status` until succeeded; a No path result means retry from a different
side, not keep pushing.

**The polling process can be skipped if you have already planned out a route ahead of
time.** Chain `move_to` → `mine_entity` → next poll-free, but **never** in parallel:
`mine_entity` checks reach immediately and fails if the move has not finished.

If `progress.last_progress_tick` hasn't changed after **3 polls** of
`get_action_status`, `cancel_action` and try the next side immediately — do not wait out
the move timeout. A waypoint inside a neighbour's collision box stalls forever (e.g. a
0.19-tile gap between two wrecks is narrower than the player). `last_progress_tick` only
appears inside `progress` on move actions; mine/craft actions return `progress: null`.
