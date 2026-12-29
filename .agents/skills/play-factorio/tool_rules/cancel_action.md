# `cancel_action` Rules

Stop the AI character and cancel its current action, returning
crafting ingredients. Params: none. Returns `status: cancelled`.

Tested: returns `{status: cancelled}` with no action running.
Use when stuck: if `progress.last_progress_tick` is unchanged
on two polls, cancel and re-stand.
