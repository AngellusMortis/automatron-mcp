# `get_action_status` Rules

Read completion, cancellation or failure of the current or most
recent action. Params: `action_id` (omit for current/most
recent).

Returns: `action_id`, `type`, `status` (`running` /
`succeeded` / `failed` / `cancelled` / `unknown`),
`detail`, `started_tick`, `finished_tick`, `progress`.

Tested: move → `progress` has `phase`, `waypoint_index`,
`last_progress_tick`; mine/craft → `progress: null`.
Effective mine time = `finished_tick - started_tick` (e.g.
66 ticks for a tested tree). Poll until `status` is not
`running` before the next action that depends on it — a
parallel `mine_entity` fails while a move is still running.
