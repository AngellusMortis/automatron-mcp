# `move_to` Rules

Entities have a collision box. You can use `list_prototypes` to find the bounding boxes
of an entity. `collision_box` is an offset, so the absolute bounding box is entity
position + offset. Calculate these for any entities along your path and at your
destination before moving. Stand 0.6–1.7 tiles outside the edge of an entity and never
move to an entity's center.

**Stand on the closest side**, not always south: pick the box edge
nearest the player's previous position, so the route snakes
instead of backtracking. Precompute stand coordinates in the plan
(main agent) — subagents should not recalculate them.

Collision boxes are per-prototype/per-surface: re-check on a new
planet before reusing a stand offset.

To ensure you do not get stuck while navigating, `move_to` returns `running`, then you
poll `get_action_status` until succeeded; a No path result means retry from a different
side, not keep pushing.

**The polling process can be skipped if you have already planned out a route ahead of
time.** Chain `move_to` → `mine_entity` → next poll-free, but **never** in parallel:
`mine_entity` checks reach immediately and fails if the move has not finished.

If `progress.last_progress_tick` hasn't changed on two polls of `get_action_status`,
`cancel_action`, check `get_player_status` — if within 2 tiles of the box edge,
transfer/mine from there; otherwise retry offset by ~1 tile. `last_progress_tick` only
appears inside `progress` on move actions; mine/craft actions return `progress: null`.
