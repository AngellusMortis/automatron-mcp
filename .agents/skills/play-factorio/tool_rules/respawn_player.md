# `respawn_player` Rules

`Scope: player.` Respawn the AI character if it is dead or absent.
No params.

Returns: `respawned` (bool), `unit_number`, `surface`, `position`.

Tested: alive character at (0, 0) returned `respawned: false` with
its existing unit_number/position — a no-op when already alive.
Only call it when dead/absent; do not use it to teleport.
