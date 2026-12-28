# Mod

## What It Is

`mod/src/` is the Factorio mod `automatron-mcp` 0.1.6, titled _Automatron MCP_. It needs
Factorio 2.1 (`base >= 2.1.0`). It is a control-stage mod only: one `control.lua` with
four libraries, and no prototypes, settings or locale files.

## What It Does

- Keeps one independent engineer in the game: a `character` entity of the `player` force
  with the name tag `Automatron engineer`, which no player controls.
- Answers JSON requests that arrive as a console command over RCON, and offers the same
  operations to other mods through a remote interface.
- Runs the engineer's walking, mining, crafting and shooting tick by tick with the
  engine's own mechanics.
- Reads the world: entities, belt lanes and fluid ports, prototypes, recipes, research
  and trains.
- Works with native blueprints: it catalogs the libraries, imports, exports and captures
  blueprints, finds free sites and places plans as ghosts.
- Gives players a camera panel that follows the engineer and saves screenshots. A shot
  requested by the server needs the explicit consent of a player.
- Stores everything in the save, under `storage.automatron_mcp`.

[Mod API](api.md) documents the commands, the camera panel, the remote interface and
the operations. [Architecture](../architecture.md) documents the request protocol.

## Source Guide

### Layout

| Path                 | Contents                                                                                       |
| -------------------- | ---------------------------------------------------------------------------------------------- |
| `info.json`          | Mod name, version, title, author, Factorio version and dependencies                            |
| `changelog.txt`      | Changelog in Factorio's format, shown in the game                                              |
| `thumbnail.png`      | Picture shown in the mod list                                                                  |
| `control.lua`        | Entry point: state, operation registry, command dispatcher, event wiring and remote interfaces |
| `lib/agent.lua`      | The engineer: spawning, actions and the operations that are bound to reach and inventory       |
| `lib/world.lua`      | World queries, entity records and the memory of entity references                              |
| `lib/blueprints.lua` | Blueprint references, stored blueprints, site search and construction plans                    |
| `lib/camera.lua`     | The camera panel, screenshots and the consent for remote shots                                 |
| `tools/read/*.lua`   | Read-only handlers, grouped like `mcp/.../tools/read/` (no AI engineer, no save mutation)      |
| `tools/write/*.lua`  | Handlers that mutate save state directly, grouped like `mcp/.../tools/write/`                  |
| `tools/player/*.lua` | Handlers acting through the AI engineer, grouped like `mcp/.../tools/player/`                  |
| `lib/planner.lua`    | The production-planning engine behind `plan_production` (read-only, no handlers)               |

Every handler receives the state table as its first argument. The code calls it `s`, and
`p` is the table of request parameters.

### `control.lua`

| Name          | Role                                                                                                                                                                                                                               |
| ------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `state`       | Returns `storage.automatron_mcp` and creates it on first use                                                                                                                                                                       |
| `operations`  | The registry. It merges the `operations` tables of `agent`, `world` and `blueprints` and adds `ping` and `help`.                                                                                                                   |
| `server_only` | Holds `camera_shot`. The command dispatcher looks here too. The remote interface does not.                                                                                                                                         |
| `dispatch`    | Handler of `/mcp`. A command from a player can only toggle the camera. A command without a player is parsed as a JSON request, answered from the response cache when its ID is known, and otherwise run inside `pcall` and cached. |
| `listen`      | Registers an event handler that receives the state table                                                                                                                                                                           |
| `interface`   | The functions `get_agent` and `invoke`, registered as the remote interface `automatron-mcp`                                                                                                                                        |

### `lib/agent.lua`

| Names                                                           | Role                                                                                                                |
| --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `spawn`, `schedule_respawn`, `M.initialize`, `M.entity_died`    | Lifecycle of the engineer                                                                                           |
| `begin`, `stop`                                                 | Create an action with its deadline, and end it and move it to `last_action`                                         |
| `M.tick`                                                        | Runs on every tick: respawns the engineer, enforces the heartbeat and the deadline, and advances the running action |
| `M.path_finished`                                               | Receives the pathfinder result for a move                                                                           |
| `move_waypoint`, `move_progress`                                | Build the `progress` object of a move                                                                               |
| `target`, `target_at_position`                                  | Find an entity within reach by unit number or by position                                                           |
| `transfer_target`                                               | The strict selector used by `transfer_items` and by pickup previews                                                 |
| `inventory`                                                     | Resolves an inventory by index or by `defines.inventory` name                                                       |
| `check_placement`, `stand_candidate`, `in_build_reach`          | The checks shared by `place_entity` and `preflight_action`                                                          |
| `map_position`, `positive_integer`, `requested_surface_matches` | Parameter validation                                                                                                |

Operations: `respawn_agent`, `agent_status`, `move_to`, `mine_entity`, `craft`,
`action_status`, `cancel_action`, `preflight_action`, `place_entity`,
`entity_inventory`, `transfer_items`, `configure_entity`, `shoot_at`.

### `lib/world.lua`

| Names        | Role                                                                                        |
| ------------ | ------------------------------------------------------------------------------------------- |
| `M.entity`   | Builds an entity record, basic or detailed                                                  |
| `safe`       | Reads a property that some entity types do not support and returns nothing on error         |
| `M.remember` | Stores an entity under its unit number in `entity_refs`                                     |
| `M.target`   | Resolves a selector and prefers remembered references                                       |
| `M.surface`  | Picks the surface: the `surface` parameter, else the engineer's surface, else `nauvis`      |
| `slots`      | Groups `defines.inventory` by index. This is where the `aliases` of an inventory come from. |

Operations: `world`, `observe`, `inspect_entity`, `inspect_flow`, `prototypes`,
`recipes`, `research`, `trains`.

### `lib/blueprints.lua`

| Names                | Role                                                                                                                            |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `owned`, `allocate`  | The script inventory that holds the mod's blueprints. `allocate` returns a free slot and doubles the inventory when it is full. |
| `resolve`            | Turns a `ref` string into a library record or an item stack                                                                     |
| `children`, `export` | The contents of a book, and the exchange string of a record or a stack                                                          |
| `metadata`, `visit`  | Build a catalog entry, and walk records and books for the catalog                                                               |
| `rotate`, `bounds`   | Compute the footprint of a blueprint at a position and direction from the selection boxes of its entities                       |

Operations: `blueprint_catalog`, `blueprint_import`, `blueprint_export`,
`blueprint_capture`, `blueprint_inspect`, `find_sites`, `plan_create`, `plan_inspect`,
`plan_preview`, `plan_apply`.

### `lib/camera.lua`

| Names                                                                                                         | Role                                                              |
| ------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| Constants at the top                                                                                          | GUI element names, presets, cooldowns and the screenshot path     |
| `C.toggle`                                                                                                    | Builds or destroys the panel of a player                          |
| `refresh_view`, `effective_inset_pixels`, `set_view_visible`                                                  | Move the live view and hide it when its area is not fully visible |
| `eligible_engineer`                                                                                           | Decides whether a player may see the engineer                     |
| `rectangle_visible`                                                                                           | Checks that every chunk of a rectangle is visible to a force      |
| `take_shot`                                                                                                   | Requests a screenshot on the client of one player                 |
| `refresh_png`, `stop_refresh`                                                                                 | The one-minute refresh of the local PNG                           |
| `C.shot`, `parse_request`, `parse_size`                                                                       | The `camera_shot` operation and its validation                    |
| `C.gui_click`, `C.selection_changed`, `C.text_changed`                                                        | Handlers of the panel controls                                    |
| `C.player_changed`, `C.player_left`, `C.player_removed`, `C.entity_died`, `C.configuration_changed`, `C.tick` | Keep panels, sessions and consent consistent with the game        |

`camera.lua` exports no `operations` table. Its one operation, `camera_shot`, is
registered by `control.lua` as server-only.

## Events

| Event                                                                                                                                                             | Handlers                                           |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------- |
| `on_init`                                                                                                                                                         | `agent.initialize`                                 |
| `on_configuration_changed`                                                                                                                                        | `agent.initialize`, `camera.configuration_changed` |
| `on_tick`                                                                                                                                                         | `agent.tick`, `camera.tick`                        |
| `on_entity_died`, filtered to the type `character`                                                                                                                | `camera.entity_died`, `agent.entity_died`          |
| `on_script_path_request_finished`                                                                                                                                 | `agent.path_finished`                              |
| `on_gui_click`                                                                                                                                                    | `camera.gui_click`                                 |
| `on_gui_selection_state_changed`                                                                                                                                  | `camera.selection_changed`                         |
| `on_gui_text_changed`                                                                                                                                             | `camera.text_changed`                              |
| `on_player_changed_force`, `on_player_changed_surface`, `on_player_controller_changed`, `on_player_display_resolution_changed`, `on_player_display_scale_changed` | `camera.player_changed`                            |
| `on_player_joined_game`, `on_player_left_game`                                                                                                                    | `camera.player_left`                               |
| `on_player_removed`                                                                                                                                               | `camera.player_removed`                            |

## Saved State

All state is in `storage.automatron_mcp`, so it is part of the save.

| Key                                        | Owner            | Contents                                                                                                                                                                                                                                                              |
| ------------------------------------------ | ---------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `cache`, `cache_order`                     | `control.lua`    | Encoded responses of the 512 most recent request IDs, and their order                                                                                                                                                                                                 |
| `heartbeat`                                | `control.lua`    | Tick of the last RCON request or `ping`                                                                                                                                                                                                                               |
| `agent`                                    | `agent.lua`      | The engineer entity. Not set while it is dead.                                                                                                                                                                                                                        |
| `spawned`, `respawn_tick`, `respawn_error` | `agent.lua`      | Whether an engineer was ever created, when the next respawn is due and why the last attempt failed                                                                                                                                                                    |
| `action`, `last_action`, `next_action`     | `agent.lua`      | The running action, the action that finished last and the counter for action IDs                                                                                                                                                                                      |
| `entity_refs`                              | `world.lua`      | Entities by unit number, for every entity an operation has returned. Entries are never removed.                                                                                                                                                                       |
| `blueprints`                               | `blueprints.lua` | Script inventory with the stored blueprints. It starts with 16 slots and doubles when full.                                                                                                                                                                           |
| `plans`, `next_plan`                       | `blueprints.lua` | Construction plans by ID and the counter for plan IDs. Plans are never removed.                                                                                                                                                                                       |
| `camera`                                   | `camera.lua`     | `open` (panel sessions by player index), `players` (saved preset and size by player index), `owner` and `owner_index` (the player who allows remote shots), `last_remote` (tick of the last remote shot) and `dead_unit` (unit number of the engineer that died last) |

## Engineer Lifecycle

- `agent.initialize` creates the engineer when a save starts with the mod and when the
  mod is added to an existing save.
- The engineer appears at the first free spot within 32 tiles of the spawn position of
  the `player` force, on `nauvis` or on the first surface when `nauvis` does not exist.
- When the engineer dies, the mod fails the running action with the detail
  `Character died`, clears the reference and schedules a respawn 300 ticks later.
  `agent.tick` does the same when the entity becomes invalid for any other reason.
- When no engineer can be created, the reason is stored in `respawn_error` and the mod
  tries again every 60 ticks.
- The replacement has an empty inventory. The mod does not touch the corpse, its items
  or any player.

## Adding an Operation

1. Pick the library that fits and add `M.operations.<name> = function(s, p) ... end`.
2. Validate with `assert(condition, "Message")`. The message becomes the `error` of the
   response.
3. Return a table that `helpers.table_to_json` can encode.
4. Add the matching tool to the MCP server. See
   [Adding a Tool](../mcp/index.md#adding-a-tool).

- `control.lua` registers every entry of the three `operations` tables. A new operation
  is available at once to the console command and to the remote interface, and `ping`
  lists it in `capabilities`.
- An operation that takes game time creates an action with `begin`, is advanced in
  `M.tick` and ends with `stop`. These are local to `lib/agent.lua`, so such an
  operation belongs there.
- A new library with its own `operations` table has to be added to the list that
  `control.lua` merges.
