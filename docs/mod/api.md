# Mod API

The mod is used from inside the game in two ways:

| Interface                             | Used By                  | Purpose                                                                                         |
| ------------------------------------- | ------------------------ | ----------------------------------------------------------------------------------------------- |
| [Console commands](#console-commands) | Players and RCON clients | Toggle the Automatron panel, send JSON requests                                                 |
| [Automatron panel](#camera-panel)     | Players                  | Watch the engineer, see its health, action and item count, save screenshots, allow remote shots |
| [Operations](#operations)             | The MCP server           | Everything the engineer and the bridge can do                                                   |

## Console Commands

The mod registers `/mcp`. Its handler runs on the mod's state.

| Sent By  | Command                             | Effect                                                                                                                                                                                                                                                             |
| -------- | ----------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A player | `/automatron`                       | Opens or closes the Automatron panel of that player                                                                                                                                                                                                                |
| A player | `/automatron health`                | Prints `mcp health: N/N passed` for that player                                                                                                                                                                                                                    |
| A player | `/automatron health json`           | Prints the full health report as JSON                                                                                                                                                                                                                              |
| A player | `/automatron token [scope1,scope2]` | Requests a personal MCP token. Scopes default to the allowed list (`automatron-mcp-token-scopes`); `read` is always granted and never duplicated. A player off the `automatron-mcp-token-players` allow-list (when non-empty) gets a notice and nothing is queued. |
| A player | `/automatron` with anything else    | Prints `Usage: /automatron                                                                                                                                                                                                                                         | /automatron health [json]` to that player |
| RCON     | `/mcp <json>`                       | Runs one operation and prints a JSON response                                                                                                                                                                                                                      |

- A command that a player types never reaches the JSON dispatcher, so operations cannot
  be run from the chat.
- [Wire Protocol](../architecture.md#wire-protocol) describes the JSON request and its
  response.
- A request typed at the server console runs too, but the response is only printed to an
  RCON connection.

A raw request from an RCON client:

```text
/mcp {"id":"status-1","operation":"player_status","params":{}}
```

## Camera Panel

Any player opens the panel with this command, and closes it the same way:

```text
/automatron
```

The panel is titled _Automatron_ and sits on the left of the screen.

| Control                     | Effect                                                                                                                                                                                                                              |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Live view                   | A 384 by 256 inset that follows the engineer at the zoom of the preset. The label _Live view unavailable_ replaces it when the viewer is not eligible, the area is not fully visible or the game window is too small for the inset. |
| Status                      | The engineer's health bar, current action and item count, refreshed every tick. Empty while no eligible engineer exists.                                                                                                            |
| Preset list                 | Sets the zoom of the live view and the default PNG size                                                                                                                                                                             |
| Save icon (bottom right)    | Writes one screenshot on the client of this player. At most one every 60 ticks.                                                                                                                                                     |
| Refresh icon (bottom right) | Rewrites the same file every 300 ticks for 3600 ticks while the panel is open. A second click stops it.                                                                                                                             |
| Remote icon (bottom right)  | Volunteers the client of this player for shots that the server requests                                                                                                                                                             |
| Close (top right)           | Closes the panel                                                                                                                                                                                                                    |

| Preset     | Zoom | PNG Size     | Alt-Mode Icons by Default |
| ---------- | ---- | ------------ | ------------------------- |
| `detail`   | 2    | 640 by 384   | Yes                       |
| `work`     | 1    | 960 by 540   | Yes                       |
| `overview` | 0.5  | 1280 by 720  | No                        |
| `survey`   | 0.2  | 1920 by 1080 | No                        |

- `work` is the preset of a new player. Preset and size are saved per player.
- Every screenshot overwrites `script-output/automatron/latest.png` in the user
  data directory of the client that renders it. The server and the other players get no
  file.
- The live view and every shot need an eligible viewer: a connected player who controls
  a normal character, stands on the surface of the engineer and belongs to its force.
  The engineer must be alive.
- The whole frame must be visible to the viewer's force. A shot of an area that is
  partly hidden is refused, which is why a closer preset or a smaller size can help.

### Remote Shots

`camera_shot` is the operation behind the `request_camera_shot` tool (player
scope). It takes a screenshot through the client of one volunteer.

- A player volunteers by clicking _Allow remote shots_. The button then reads
  _Stop allowing remote shots_.
- One player can volunteer at a time. A second player is told that another player has
  already volunteered.
- The consent stays until the volunteer clicks the button again or is removed from the
  game. Closing the panel or reconnecting does not revoke it.
- With `preset` and `resolution` both missing, the shot uses the volunteer's saved
  preset and size. With only `preset`, it uses the size of that preset. With only
  `resolution`, it uses the saved preset at that size.

The operation returns `status` and `tick`:

| Status        | Meaning                                                                                                           |
| ------------- | ----------------------------------------------------------------------------------------------------------------- |
| `queued`      | The screenshot was requested on the volunteer's client                                                            |
| `invalid`     | A parameter is unknown or malformed, or the engine refused the request                                            |
| `no-viewer`   | Nobody has volunteered, or the volunteer is not an eligible viewer right now                                      |
| `cooldown`    | Less than 300 ticks have passed since the last remote shot, or less than 60 ticks since the volunteer's last shot |
| `not-visible` | Part of the frame is not visible to the volunteer's force                                                         |

`camera_shot` accepts only the parameters `preset`, `resolution` and `show_entity_info`.
Any other key makes the request `invalid`.

## Conversation Panel

Any player opens the panel with this command, and closes it the same way:

```text
/ask gui
```

The panel is titled _Conversation_ and shows, for that player only:

- The state of the executor for each agent the player may use: _Executor
  online_ or _Executor offline for ...: messages stay queued for 10 min._
  The executor polls the queue constantly; the panel is never a message
  source itself.
- The player's own messages and the answers, each message labelled with its
  state: _received_, _thinking_, _answered_, _offline_ or _expired without
  answer_. Messages addressed to agents the player may not use are hidden.
- An agent picker, an input field, a _Send_ button and a _Copy log_ button
  that opens a selectable copy of the conversation for Ctrl+C. Pressing
  Enter in the input field sends too.

A message only enters the queue from this panel or from `/ask <agent>
<message>` typed by the player. The panel is not a window into other
players' conversations.

The `conversation_claim` snapshot names the requester (asking player's
position, surface and force), lists nearby structures within radius 32
(up to 40, at most 5 per name, `built_by_synthetic` when the engineer
placed them), lists up to 20 queueable technologies in
`research_available`, and reports ghosts near connected players with
exact positions, nearest first.

## Operations

An operation runs when `/mcp <json>` names it. It takes a set of parameters and returns
a result, or fails with an error whose message becomes the `error` of the response.
The mod has 69 operations, three of them internal-only (`poll`, `ack`,
`return_user_token`). `ping` lists them all as `capabilities`.

[MCP Tools](../mcp/tools.md) describes what each operation does, its parameters and its
result under the name of its tool. The tables below list each operation with every
parameter it accepts, its defaults in parentheses, and the parameters that the tool does
not pass on.

### Scope Probes

| Operation        | MCP Tool | Parameters | Not in the Tool |
| ---------------- | -------- | ---------- | --------------- |
| `admin_enabled`  | none     | none       |                 |
| `player_enabled` | none     | none       |                 |
| `write_enabled`  | none     | none       |                 |
| `agent_enabled`  | none     | none       |                 |

Each returns `{enabled = ...}` for its scope and never fails. They are the
read-scope operations the MCP server polls to hide tools and prompts.

`poll` is the heartbeat operation: `ping` plus the mod's pending message
queue (`messages`). Scope changes enqueue a `scopes_changed` message;
`/automatron token` enqueues a `create_user_token` message with payload
`{username, scopes}`. The heartbeat drains the queue and acks each
message after applying it: for `create_user_token` it mints a token
and calls the internal-only `return_user_token` operation, which pops
a GUI for the requesting player with the token in a read-only text box
and its expiration. `ack` removes one message by `id` and is idempotent.

### Connection and World

| Operation        | MCP Tool                                             | Parameters                                                                                                                   | Not in the Tool |
| ---------------- | ---------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- | --------------- |
| `ping`           | [`automatron_ping`](../mcp/tools.md#automatron_ping) | none                                                                                                                         |                 |
| `help`           | none                                                 | none                                                                                                                         |                 |
| `world`          | [`get_world`](../mcp/tools.md#get_world)             | none                                                                                                                         |                 |
| `observe`        | [`observe`](../mcp/tools.md#observe)                 | `surface`, `area`, `position`, `radius` (32), `names`, `types`, `statuses`, `force`, `detailed`, `offset` (0), `limit` (100) | `force`         |
| `vision`         | [`vision`](../mcp/tools.md#vision)                   | `x`, `y`, `size` (48), `surface`, `force`                                                                                    |                 |
| `inspect_entity` | [`inspect_entity`](../mcp/tools.md#inspect_entity)   | `unit_number`, `name`, `position`, `surface`                                                                                 |                 |
| `inspect_flow`   | [`inspect_flow`](../mcp/tools.md#inspect_flow)       | `unit_number`, `name`, `position`, `surface`                                                                                 |                 |

### Engineer

| Operation          | MCP Tool                                                 | Parameters                                                                                                                                                          | Not in the Tool      |
| ------------------ | -------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- |
| `player_status`    | [`get_player_status`](../mcp/tools.md#get_player_status) | none                                                                                                                                                                |                      |
| `respawn_player`   | [`respawn_player`](../mcp/tools.md#respawn_player)       | none                                                                                                                                                                |                      |
| `rename_player`    | [`rename_player`](../mcp/tools.md#rename_player)         | `name`                                                                                                                                                              |                      |
| `set_player_color` | [`set_player_color`](../mcp/tools.md#set_player_color)   | `r`, `g`, `b`                                                                                                                                                       |                      |
| `move_to`          | [`move_to`](../mcp/tools.md#move_to)                     | `x`, `y`, `surface`, `within` (0.5), `timeout` (120)                                                                                                                |                      |
| `mine_entity`      | [`mine_entity`](../mcp/tools.md#mine_entity)             | `unit_number`, `name`, `position`, `surface`, `count` (1), `timeout` (120)                                                                                          |                      |
| `craft`            | [`craft`](../mcp/tools.md#craft)                         | `recipe`, `count` (1), `quality`, `timeout` (120)                                                                                                                   | `timeout`            |
| `shoot_at`         | [`shoot_at`](../mcp/tools.md#shoot_at)                   | `position`, `seconds` (2)                                                                                                                                           |                      |
| `action_status`    | [`get_action_status`](../mcp/tools.md#get_action_status) | `action_id`                                                                                                                                                         |                      |
| `cancel_action`    | [`cancel_action`](../mcp/tools.md#cancel_action)         | none                                                                                                                                                                |                      |
| `preflight_action` | [`preflight_action`](../mcp/tools.md#preflight_action)   | `kind`, `item`, `position`, `direction` (0), `underground_type`, `quality` (`normal`), `count` (1), `inventory`, `unit_number`, `name`, `surface`, `stand_position` |                      |
| `place_entity`     | [`place_entity`](../mcp/tools.md#place_entity)           | `item`, `position`, `direction` (0), `quality` (`normal`), `underground_type`, `surface`                                                                            | `surface`            |
| `transfer_items`   | [`transfer_items`](../mcp/tools.md#transfer_items)       | `item`, `count`, `direction`, `unit_number`, `name`, `position`, `surface`, `inventory`, `quality` (`normal`)                                                       |                      |
| `configure_entity` | [`configure_entity`](../mcp/tools.md#configure_entity)   | `unit_number`, `name`, `position`, `surface`, `recipe`, `quality`, `rotate`, `reverse`, `direction`, `station_name`, `control_parameters`                           | `quality`, `reverse` |
| `entity_inventory` | none                                                     | `unit_number`, `name`, `position`, `surface`, `inventory`                                                                                                           |                      |

### Prototypes, Recipes, Research and Trains

| Operation           | MCP Tool                                                 | Parameters                                                                                      | Not in the Tool |
| ------------------- | -------------------------------------------------------- | ----------------------------------------------------------------------------------------------- | --------------- |
| `prototypes`        | [`list_prototypes`](../mcp/tools.md#list_prototypes)     | `kind` (`entity`), `query`, `offset` (0), `limit` (100)                                         |                 |
| `attention`         | [`attention`](../mcp/tools.md#attention)                 | `surface`, `force`, `position`, `radius`, `limit` (20), `scan_cap` (2500), `initiative` (false) |                 |
| `recipes`           | [`list_recipes`](../mcp/tools.md#list_recipes)           | `query`, `include_locked`, `force`, `offset` (0), `limit` (50)                                  | `force`         |
| `find_recipes`      | [`find_recipes`](../mcp/tools.md#find_recipes)           | `query`, `category`, `force`, `include_locked`, `offset` (0), `limit` (50)                      |                 |
| `recipe_machines`   | [`recipe_machines`](../mcp/tools.md#recipe_machines)     | `recipe`, `force`                                                                               |                 |
| `recipe_details`    | [`recipe_details`](../mcp/tools.md#recipe_details)       | `recipe`, `force`                                                                               |                 |
| `game_reference`    | [`game_reference`](../mcp/tools.md#game_reference)       | `kind` (`entity`), `query`, `offset` (0), `limit` (100)                                         |                 |
| `research_status`   | [`research_status`](../mcp/tools.md#research_status)     | `force`, `technology`                                                                           |                 |
| `list_platforms`    | [`list_platforms`](../mcp/tools.md#list_platforms)       | none                                                                                            |                 |
| `production_sample` | [`production_sample`](../mcp/tools.md#production_sample) | `item`, `force`, `surface`, `window`                                                            |                 |
| `belt_route`        | [`belt_route`](../mcp/tools.md#belt_route)               | `from_position`, `to_position`, `surface`                                                       |                 |
| `make_blueprint`    | [`make_blueprint`](../mcp/tools.md#make_blueprint)       | `name`, `entities`, `surface`, `position`                                                       |                 |
| `prepare_blueprint` | [`prepare_blueprint`](../mcp/tools.md#prepare_blueprint) | `job_id`, `ref`                                                                                 |                 |
| `deploy_ghosts`     | [`deploy_ghosts`](../mcp/tools.md#deploy_ghosts)         | `job_id`, `surface`, `position`                                                                 |                 |
| `inspect_job`       | [`inspect_job`](../mcp/tools.md#inspect_job)             | `job_id`                                                                                        |                 |
| `factory_history`   | [`factory_history`](../mcp/tools.md#factory_history)     | `force`, `limit` (20)                                                                           |                 |
| `research`          | [`research`](../mcp/tools.md#research)                   | `start`, `force`                                                                                |                 |
| `trains`            | [`trains`](../mcp/tools.md#trains)                       | `train_id`, `surface`, `force` (`player`), `manual_mode`, `schedule`, `go_to_station`           | `force`         |

### Blueprints and Plans

| Operation           | MCP Tool                                                 | Parameters                                                                                                                 | Not in the Tool |
| ------------------- | -------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------- | --------------- |
| `blueprint_catalog` | [`blueprint_catalog`](../mcp/tools.md#blueprint_catalog) | `ref`, `query`, `recursive`, `offset` (0), `limit` (100)                                                                   |                 |
| `blueprint_capture` | [`capture_blueprint`](../mcp/tools.md#capture_blueprint) | `surface`, `area`, `label` (`Captured layout`), `include_tiles`, `include_trains`, `force` (`player`)                      | `force`         |
| `blueprint_import`  | [`import_blueprint`](../mcp/tools.md#import_blueprint)   | `data`                                                                                                                     |                 |
| `blueprint_export`  | [`export_blueprint`](../mcp/tools.md#export_blueprint)   | `ref`                                                                                                                      |                 |
| `blueprint_inspect` | [`inspect_blueprint`](../mcp/tools.md#inspect_blueprint) | `ref`, `include_entities`, `direction` (0)                                                                                 | `direction`     |
| `find_sites`        | [`find_sites`](../mcp/tools.md#find_sites)               | `ref`, `surface`, `area`, `direction` (0), `step` (32), `allow_resources`, `force` (`player`), `offset` (0), `limit` (200) | `force`         |
| `plan_create`       | [`create_plan`](../mcp/tools.md#create_plan)             | `surface`, `components`, `label` (`Construction plan`), `force` (`player`)                                                 | `force`         |
| `plan_inspect`      | [`inspect_plan`](../mcp/tools.md#inspect_plan)           | `plan_id`                                                                                                                  |                 |
| `plan_preview`      | [`preview_plan`](../mcp/tools.md#preview_plan)           | `plan_id`, `seconds` (60)                                                                                                  |                 |
| `plan_apply`        | [`apply_plan`](../mcp/tools.md#apply_plan)               | `plan_id`, `mode`                                                                                                          |                 |

### Metrics, Health and Control

| Operation             | MCP Tool                                                     | Parameters          | Not in the Tool |
| --------------------- | ------------------------------------------------------------ | ------------------- | --------------- |
| `server_status`       | [`server_status`](../mcp/tools.md#server_status)             | none                |                 |
| `performance_metrics` | [`performance_metrics`](../mcp/tools.md#performance_metrics) | none                |                 |
| `memory_metrics`      | [`memory_metrics`](../mcp/tools.md#memory_metrics)           | none                |                 |
| `entity_metrics`      | [`entity_metrics`](../mcp/tools.md#entity_metrics)           | none                |                 |
| `health`              | [`health`](../mcp/tools.md#health)                           | none                |                 |
| `execute_command`     | [`execute_command`](../mcp/tools.md#execute_command)         | `name`, `parameter` |                 |
| `set_game_speed`      | [`set_game_speed`](../mcp/tools.md#set_game_speed)           | `speed`             |                 |
| `set_tick_paused`     | [`set_tick_paused`](../mcp/tools.md#set_tick_paused)         | `tick_paused`       |                 |
| `save_game`           | [`save_game`](../mcp/tools.md#save_game)                     | none                |                 |

### Chat

| Operation       | MCP Tool                               | Parameters       |
| --------------- | -------------------------------------- | ---------------- |
| `chat_announce` | [`announce`](../mcp/tools.md#announce) | `text`           |
| `chat_say`      | [`say`](../mcp/tools.md#say)           | `text`, `player` |

The `chat` scope is `automatron-mcp-chat-enabled` (default on). The
`agent` scope requires `chat`: when chat is off, the agent scope is
off too, in the mod and on the MCP server.

### Diagnostics

| Operation                 | MCP Tool                                                             | Parameters                                         |
| ------------------------- | -------------------------------------------------------------------- | -------------------------------------------------- |
| `inspect_area`            | [`inspect_area`](../mcp/tools.md#inspect_area)                       | `surface`, `position`, `radius` (64), `limit` (20) |
| `inspect_power`           | [`inspect_power`](../mcp/tools.md#inspect_power)                     | `surface`, `limit` (20)                            |
| `base_power_overview`     | [`base_power_overview`](../mcp/tools.md#base_power_overview)         | `surface`, `limit` (20)                            |
| `inspect_threats`         | [`inspect_threats`](../mcp/tools.md#inspect_threats)                 | `surface`, `position`, `radius` (64), `limit` (20) |
| `inspect_pollution`       | [`inspect_pollution`](../mcp/tools.md#inspect_pollution)             | `surface`, `position`, `radius` (64), `limit` (20) |
| `inspect_defenses`        | [`inspect_defenses`](../mcp/tools.md#inspect_defenses)               | `surface`, `position`, `radius` (64), `limit` (20) |
| `base_defenses_overview`  | [`base_defenses_overview`](../mcp/tools.md#base_defenses_overview)   | `surface`, `position`, `radius` (64), `limit` (20) |
| `logistic_networks`       | [`logistic_networks`](../mcp/tools.md#logistic_networks)             | `surface`, `item`, `limit` (20)                    |
| `inspect_transport`       | [`inspect_transport`](../mcp/tools.md#inspect_transport)             | `surface`, `position`, `radius` (64), `limit` (20) |
| `inspect_resources`       | [`inspect_resources`](../mcp/tools.md#inspect_resources)             | `surface`, `position`, `radius` (64), `limit` (20) |
| `base_resources_overview` | [`base_resources_overview`](../mcp/tools.md#base_resources_overview) | `surface`, `position`, `radius` (64), `limit` (20) |
| `list_trains`             | [`list_trains`](../mcp/tools.md#list_trains)                         | `surface`                                          |

### Chemistry and Regions

| Operation                 | MCP Tool                                                             | Parameters                                           |
| ------------------------- | -------------------------------------------------------------------- | ---------------------------------------------------- |
| `fluid_ports`             | [`fluid_ports`](../mcp/tools.md#fluid_ports)                         | `recipe`, `machine`                                  |
| `compile_chemical_cell`   | [`compile_chemical_cell`](../mcp/tools.md#compile_chemical_cell)     | `recipe`, `machine`, `product`, `rate` (60), `sinks` |
| `test_chemical_cell`      | [`test_chemical_cell`](../mcp/tools.md#test_chemical_cell)           | `cell_id`, `seconds` (60)                            |
| `prepare_chemical_cell`   | [`prepare_chemical_cell`](../mcp/tools.md#prepare_chemical_cell)     | `cell_id`, `trial_id`, `seconds` (60), `offset`      |
| `register_region`         | [`register_region`](../mcp/tools.md#register_region)                 | `name`, `area`, `targets`                            |
| `read_memory`             | [`read_memory`](../mcp/tools.md#read_memory)                         | `key`                                                |
| `write_memory`            | [`write_memory`](../mcp/tools.md#write_memory)                       | `key`, `value`                                       |
| `world_overview`          | [`world_overview`](../mcp/tools.md#world_overview)                   | none                                                 |
| `region_scan`             | [`region_scan`](../mcp/tools.md#region_scan)                         | `name`, `surface`                                    |
| `events_since`            | [`events_since`](../mcp/tools.md#events_since)                       | `after` (0)                                          |
| `trace_shortage`          | [`trace_shortage`](../mcp/tools.md#trace_shortage)                   | `region`, `recipe`                                   |
| `compile_production_line` | [`compile_production_line`](../mcp/tools.md#compile_production_line) | `recipe`, `plan_id` (0)                              |
| `regional_route`          | [`regional_route`](../mcp/tools.md#regional_route)                   | `start`, `end`, `exit_direction` (4)                 |
| `simulate_line`           | [`simulate_line`](../mcp/tools.md#simulate_line)                     | `line_id`, `seconds` (60)                            |
| `prepare_validated_line`  | [`prepare_validated_line`](../mcp/tools.md#prepare_validated_line)   | `line_id`, `trial_id`, `offset`                      |

### Conversation

| Operation        | MCP Tool                                           | Parameters         | Not in the Tool |
| ---------------- | -------------------------------------------------- | ------------------ | --------------- |
| `register_agent` | [`register_agent`](../mcp/tools.md#register_agent) | `agent`, `players` |                 |

### Camera

| Operation     | MCP Tool                                                     | Parameters                                 | Not in the Tool |
| ------------- | ------------------------------------------------------------ | ------------------------------------------ | --------------- |
| `camera_shot` | [`request_camera_shot`](../mcp/tools.md#request_camera_shot) | `preset`, `resolution`, `show_entity_info` |                 |

### Operations Without a Tool

| Operation          | Behaviour                                                                                                                                                                                                                                                       |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `help`             | Returns the sorted list of operation names, the same list that `ping` returns as `capabilities`                                                                                                                                                                 |
| `entity_inventory` | Reads one inventory of an entity within reach. The selector is `unit_number`, or `position` with an optional `name`. `inventory` is an index or a `defines.inventory` name, and the main inventory when missing. Returns `contents`, `slots` and `empty_slots`. |

### Parameters Without a Tool Argument

| Operation           | Parameter   | Effect                                                                                                             |
| ------------------- | ----------- | ------------------------------------------------------------------------------------------------------------------ |
| `observe`           | `force`     | Only entities of this force                                                                                        |
| `craft`             | `timeout`   | Seconds of game time before the action fails                                                                       |
| `place_entity`      | `surface`   | Surface the caller expects the engineer to be on. A different surface fails with `Position is on another surface`. |
| `configure_entity`  | `quality`   | Quality of the `recipe`                                                                                            |
| `configure_entity`  | `reverse`   | Makes `rotate` turn the other way                                                                                  |
| `recipes`           | `force`     | Force whose recipes are listed                                                                                     |
| `trains`            | `force`     | Force whose trains are listed                                                                                      |
| `blueprint_capture` | `force`     | Force whose entities are captured                                                                                  |
| `blueprint_inspect` | `direction` | Rotation applied to `bounds`: 0, 4, 8 or 12                                                                        |
| `find_sites`        | `force`     | Force whose entities block a site                                                                                  |
| `plan_create`       | `force`     | Force that owns the ghosts and sees the preview                                                                    |

### Defaults

- A missing `surface` means the surface of the engineer, or `nauvis` when there is no
  engineer. The tools `observe`, `inspect_entity` and `inspect_flow` always send
  `nauvis` unless the caller names a surface.
- A missing `force` means `player` for trains, blueprints, sites and plans. For
  `recipes` and `research` it means the force of the engineer, or `player` when there is
  no engineer. The `research` tool always sends `player` unless the caller names a
  force. For `observe` it means every force.
- `prototypes` accepts every key of the engine's `prototypes` object as `kind`. The tool
  allows five of them.
- The engineer operations accept a position as `{x, y}` fields or as a two-element
  array. `find_sites` accepts its area as `left_top` and `right_bottom` or as two such
  arrays.
- `limit` is capped at 1000, and at 500 for `recipes`.

## Scope Toggles

Four runtime-global settings, one per MCP scope, turn a scope off in the
game. All default on; `read` has no setting and cannot be disabled. Turn one
off and its operations become no-ops (returning `ok = false`, an empty list
or an error instead of mutating state), its commands and GUI go away, and
the MCP server hides its tools and prompts (see
[MCP Index](../mcp/index.md#scopes)).

| Setting                               | Scope    | Effect when off                                                                                                                                                                                                                                               |
| ------------------------------------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `automatron-mcp-admin-enabled`        | `admin`  | `execute_command`, `set_game_speed` and `set_tick_paused` no-op and fail with an `admin scope is disabled` error; `set_game_speed` keeps the current speed, `set_tick_paused` keeps the current pause state                                                   |
| `automatron-mcp-player-enabled`       | `player` | The engineer is destroyed (and respawned when the scope comes back on), the Automatron toolbar button and any open Automatron panel are removed, and `/automatron name` and `/automatron color` print a disabled notice. Player operations fail with an error |
| `automatron-mcp-write-enabled`        | `write`  | Write operations no-op / return `ok = false` or an empty list, and do not mutate the save                                                                                                                                                                     |
| `automatron-mcp-conversation-enabled` | `agent`  | The conversation queue, `/ask` and the conversation panel are disabled                                                                                                                                                                                        |

The matching `*_enabled` operation reports the setting, so a client can
check a scope without knowing its setting name.

Two more settings are per-player (`runtime-per-user`, Mod settings →
Player), not scope toggles. `automatron-mcp-automatron-button` and
`automatron-mcp-conversation-button` (both default on) hide the matching
toolbar button for that player only; the panels still open via
`/automatron` and `/ask gui`.

To toggle a setting from the terminal while the server runs (`just server`),
use the `scope` recipe: `just scope <admin|player|write|agent> <on|off>`.
It writes the setting through RCON, so the MCP server picks the change up
on its next heartbeat re-probe (within 2 seconds).

The setting names and descriptions are localised in `locale/en/strings.cfg`.
All other player-visible text (GUI captions and tooltips, chat messages,
command help, the engineer name tag) is localised the same way.

## Entity Records

World operations describe an entity with the same record. `observe` returns the basic
record unless `detailed` is set. `inspect_entity` always returns the detailed one.
`observe` records omit `surface` (the result carries it at the top level), `quality`
when it is `normal`, and `direction` when it is 0 (north).

| Field                           | In       | Contents                                                                                                                                 |
| ------------------------------- | -------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `name`, `type`                  | Basic    | Prototype name and type                                                                                                                  |
| `unit_number`                   | Basic    | Unit number. Missing for entities that have none, such as resources and trees.                                                           |
| `position`, `surface`, `force`  | Basic    | Where the entity is and which force owns it                                                                                              |
| `direction`, `quality`          | Basic    | Direction and quality name                                                                                                               |
| `status`                        | Basic    | The engine's numeric entity status, for entities that have one. Filter with `statuses` on `observe`; see [Entity Statuses](statuses.md). |
| `ghost_name`                    | Basic    | Name of the entity a ghost stands for. Entity ghosts only.                                                                               |
| `amount`                        | Basic    | Remaining amount. Resources only.                                                                                                        |
| `station_name`                  | Basic    | Name of the stop. Train stops only.                                                                                                      |
| `health`                        | Detailed | Health                                                                                                                                   |
| `recipe`                        | Detailed | Name of the recipe that is set                                                                                                           |
| `fluids`                        | Detailed | Fluid contents                                                                                                                           |
| `electric_network_id`, `energy` | Detailed | Electric network and stored energy                                                                                                       |
| `inventories`                   | Detailed | One entry for each inventory the entity has                                                                                              |
| `rail_connections`              | Detailed | Connected rails. Rails only.                                                                                                             |

- An inventory entry has `index`, `name`, `slots` and `contents`. `name` is the
  inventory's role (`chest`, `crafter_input`, …). Pass `index` or `name` as the
  `inventory` parameter. Entries with zero slots are omitted.
- A rail connection has `unit_number`, `name`, `position`, `rail_direction` and
  `rail_connection_direction`.
- A detailed field is missing when the entity type does not support it.
- Every entity an operation returns is remembered by unit number, which keeps later
  lookups by `unit_number` working.

## Flow Records

`inspect_flow` returns `tick`, `entity` (a basic record) and three sections.

| Section       | Fields                                                                                   |
| ------------- | ---------------------------------------------------------------------------------------- |
| `transport`   | `supported`, `total` (the number of transport lines), `lines` and `truncated`            |
| `fluids`      | `supported`, `total` (the number of fluid storages), `storages` and `truncated`          |
| `underground` | `supported`, and for an underground belt `type`, `paired` and `partner` (a basic record) |

- A transport line has `index`, `name` (the `defines.transport_line` name of the index),
  `contents`, `contents_total` and `contents_truncated`.
- A fluid storage has `index`, `filter`, `fluid`, `empty`, `connections_supported`,
  `connections`, `connections_total` and `connections_truncated`.
- A fluid connection has `position`, `target_position`, `flow_direction`,
  `connection_type`, `connected`, `target` (a basic record of the connected entity),
  `target_fluidbox_index` and `target_pipe_connection_index`.
- The limits are 32 transport lines, 64 entries for each line, 32 fluid storages and 32
  connections for each storage. The `truncated` flags say when a limit cut something
  off.

## Actions

An action is work that takes game time. The engineer runs one at a time.

| Type    | Started By    | Succeeds When                                                      | Fails With the Detail                                  |
| ------- | ------------- | ------------------------------------------------------------------ | ------------------------------------------------------ |
| `move`  | `move_to`     | The engineer is within `within` tiles of the goal                  | `No path`, `Pathfinder is busy`, `Action time elapsed` |
| `mine`  | `mine_entity` | The main inventory holds `count` more items, or the target is gone | `Target moved out of reach`, `Action time elapsed`     |
| `craft` | `craft`       | The crafting queue is empty                                        | `Action time elapsed`                                  |
| `shoot` | `shoot_at`    | The time is up                                                     |                                                        |

- Action IDs are consecutive integers as strings: `1`, `2` and so on.
- `status` is `running`, `succeeded`, `failed` or `cancelled`. `detail` says why an
  action failed or was cancelled.
- The deadline is 60 ticks for each second of `timeout`. A `shoot` action instead ends
  as `succeeded` after `seconds`, at most 30.
- Every action fails with the detail `Character died` when the engineer dies.
- `cancel_action` ends the action as `cancelled` with the detail `Cancelled by caller`.
- A missing heartbeat ends it as `cancelled` with the detail
  `Controller heartbeat expired`. See [Heartbeat](../architecture.md#heartbeat).
- When an action ends by its deadline, the crafts of a `craft` action stay in the
  crafting queue.
- The mod keeps the running action and the one that finished last. `action_status`
  answers `unknown` for any other ID.
- While an action runs, the mod refuses `move_to`, `mine_entity`, `craft`, `shoot_at`,
  `place_entity` and `transfer_items`.

### Move Progress

`action_status` adds `progress` to a `move` action.

| Field                              | Contents                                                                                                                                              |
| ---------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `phase`                            | `path_pending` until the pathfinder answers, then `walking`, and `stalled` after 180 ticks without getting more than 0.1 tiles closer to the waypoint |
| `waypoint_index`, `waypoint_count` | The waypoint the engineer walks to and the length of the path                                                                                         |
| `waypoint`                         | Position of that waypoint                                                                                                                             |
| `last_progress_tick`               | Tick at which the engineer last got closer                                                                                                            |
| `reason_code`                      | Why the move ended without success: `no_path`, `pathfinder_busy`, `timeout` or `cancelled`                                                            |

## Preflight Results

`preflight_action` returns `can_now`, `reason`, `tick`, `surface` and `checks`, plus
`candidate` when `stand_position` is given.

| Reason              | Kind     | Meaning                                                                                         |
| ------------------- | -------- | ----------------------------------------------------------------------------------------------- |
| `ok`                | Both     | It would work now                                                                               |
| `action_running`    | Both     | An action is running                                                                            |
| `wrong_surface`     | Both     | The `surface` parameter is not the surface of the engineer, or the target is on another surface |
| `missing_item`      | Both     | For `place`, the item is not in the engineer's inventory. For `pickup`, the source holds none.  |
| `placement_blocked` | `place`  | The engine refuses the placement                                                                |
| `out_of_reach`      | Both     | The position or the target is too far away                                                      |
| `inventory_full`    | `pickup` | The engineer cannot take the item                                                               |
| `target_missing`    | `pickup` | No entity matches the selector                                                                  |

- The first failing check decides the reason. For `place` the order is `action_running`,
  `wrong_surface`, `missing_item`, `placement_blocked`, `out_of_reach`. For `pickup` it
  is `target_missing` or `wrong_surface`, then `action_running`, `missing_item`,
  `inventory_full`, `out_of_reach`.
- `checks` for `place` has the booleans `idle`, `same_surface`, `reach`, `stock` and
  `placement`.
- `checks` for `pickup` has `idle`, `same_surface`, `reach`, `stock` (the count in the
  source), `capacity` (how many the engineer can take) and `insertable`.
- A pickup also returns `transferable` (the smallest of `count`, `stock` and
  `capacity`), `partial` (`true` when that is less than `count`) and
  `capacity_is_estimate` (always `true`).
- `candidate` has `position`, `standable`, `in_reach`, `reach_is_estimate` and
  `path_checked`. `path_checked` is always `false`. For a pickup, `in_reach` compares
  the distance between the centres with the reach distance, so `reach_is_estimate` is
  `true`.

## Blueprint References

A reference names one blueprint or book.

| Form                              | Points At                                                             |
| --------------------------------- | --------------------------------------------------------------------- |
| `stored/<slot>`                   | A blueprint owned by the mod: captured, imported or copied for a plan |
| `game/<index>`                    | A record of the game blueprint library                                |
| `player/<player index>/<index>`   | A record of the blueprint library of a player                         |
| `inventory/<player index>/<slot>` | An item in the main inventory of a player                             |

- Each further `/<n>` steps into a book. `player/1/4/2` is the second entry of the book
  at index 4 in the library of player 1.
- `blueprint_catalog` returns ready-made references.
- Stored blueprints live in a script inventory in the save. Nothing removes them.

## Plan Records

| Field                            | Contents                                    |
| -------------------------------- | ------------------------------------------- |
| `id`                             | Plan ID, a consecutive integer as a string  |
| `label`                          | Label of the plan                           |
| `status`                         | `draft`, or `applied` after `plan_apply`    |
| `surface`, `force`               | Where the plan is built and for which force |
| `components`                     | The placements, in build order              |
| `applied_tick`, `created_ghosts` | Set when the plan is applied                |

A component has `ref` (the stored copy), `source_ref` (the reference the caller gave),
`position`, `direction`, `bounds` (the footprint on the map), `entity_count` and
`label`. Plans stay in the save and are never removed.

## Snapshots

Manual snapshots are created by the write-scope `snapshot_create` operation
(and read by the read-scope `snapshot_list` / `snapshot_diff`). When the
`automatron-snapshots` runtime-global setting is on (default off), the mod
stores an automatic snapshot every 3600*60 ticks (manual cap 50, automatic cap 200).
