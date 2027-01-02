# MCP Tools

The MCP server declares 71 tools. Every tool except `execute_lua` forwards to one
operation of the mod. The mod answers with an envelope:

```json
{
    "id": "5784ad02-72df-424f-8319-7c29e9d5d32b",
    "ok": true,
    "tick": 184320,
    "result": {}
}
```

`invoke` validates the envelope into an `Envelope[Model]` from `types.py` and returns
only its `result`, as a Pydantic model. FastMCP delivers that model as the tool's
structured output (`structuredContent`); each tool's return annotation names its model.

- The _Returns_ line of each tool describes the `result` model.
- A field absent from a result means the mod did not set it.
- When the mod rejects a call, the tool fails with
  `Error executing tool <tool>: <message>`. The _Errors_ line of each tool lists the
  messages of the mod.
- [Connection Errors](index.md#connection-errors) lists the failures of the connection
  itself.

## Conventions

| Concept             | Format                                                                                                    |
| ------------------- | --------------------------------------------------------------------------------------------------------- |
| Position            | `{"x": 12.5, "y": -3.5}` in map tiles                                                                     |
| Area                | `{"left_top": {"x": 0, "y": 0}, "right_bottom": {"x": 32, "y": 32}}`                                      |
| Direction           | Factorio's 16-way direction: `0` north, `4` east, `8` south, `12` west                                    |
| Quality             | A quality name such as `normal`                                                                           |
| Entity selector     | `unit_number`, or `name` together with `position`                                                         |
| Pagination          | `offset` and `limit` go in, `total` and `next_offset` come out. `next_offset` is absent on the last page. |
| Blueprint reference | A `ref` string such as `stored/3`. See [Blueprint References](../mod/api.md#blueprint-references).        |
| Unset argument      | Sent as `null`. The mod then applies its own default.                                                     |

Five kinds of tools exist, labelled on the first line of each description below.
Each kind is a scope, and the mod has a runtime-global setting that turns each
scope off in-game (all default on; `read` cannot be disabled). When a scope is
off, the MCP server hides its tools and prompts and its operations become
no-ops. See [Scope Toggles](../mod/api.md#scope-toggles).

- **read** — reads game information, without the AI engineer and without mutating
  save state: the inspection tools, `research` when it only reads, and the read-only
  blueprint and plan tools. Always enabled. Also the three advice prompts
  `recommend_research`, `what_to_build_next` and `brief_for_new_player`, which
  hold static instruction text and make no tool calls themselves.
- **write** — modifies save state directly, not through the AI engineer:
  `capture_blueprint`, `import_blueprint`, `research` when it queues a technology,
  `trains`, `create_plan` and `apply_plan`.
- **player** — acts through the AI engineer, as a normal player would. These obey
  the rules of a player character: `mine_entity`, `transfer_items` and
  `configure_entity` need the target within interaction reach, `place_entity` needs
  the position within build reach, and `craft` uses the engineer's own inventory.
- **admin** — things a normal player cannot do or that disable achievements:
  `execute_lua`, `execute_command`, `set_game_speed` and `set_tick_paused`.
- **agent** — polls and answers in-game conversation messages, neither reading
  nor mutating the world through the engineer: the `conversation_*` tools and
  the `conversation_executor` prompt.

`move_to`, `mine_entity`, `craft` and `shoot_at` start an _action_ and return at once
with an `action_id`. The engineer runs one action at a time. Poll `get_action_status`
until `status` is no longer `running`, or stop the action with `cancel_action`.
`place_entity` and `transfer_items` are refused while an action runs. See
[Actions](../mod/api.md#actions).

Most engineer tools fail with
`AI character is absent or dead; waiting for respawn or use respawn_player` while the
engineer is dead.

## Tool Index

| Tool                                                  | Operation                 | Purpose                                                   | Kind   |
| ----------------------------------------------------- | ------------------------- | --------------------------------------------------------- | ------ |
| [`automatron_ping`](#automatron_ping)                 | `ping`                    | Check the connection and list the operations              | read   |
| [`get_world`](#get_world)                             | `world`                   | List surfaces, players and forces                         | read   |
| [`observe`](#observe)                                 | `observe`                 | List the entities in an area                              | read   |
| [`vision`](#vision)                                   | `vision`                  | Read a text map of tiles around a position                | read   |
| [`inspect_entity`](#inspect_entity)                   | `inspect_entity`          | Read one entity in detail                                 | read   |
| [`inspect_flow`](#inspect_flow)                       | `inspect_flow`            | Read the belt lanes and fluid ports of one entity         | read   |
| [`get_player_status`](#get_player_status)             | `player_status`           | Read the engineer                                         | player |
| [`respawn_player`](#respawn_player)                   | `respawn_player`          | Replace a dead engineer                                   | player |
| [`rename_player`](#rename_player)                     | `rename_player`           | Rename the engineer                                       | player |
| [`set_player_color`](#set_player_color)               | `set_player_color`        | Set the engineer's color                                  | player |
| [`move_to`](#move_to)                                 | `move_to`                 | Walk to a position                                        | player |
| [`craft`](#craft)                                     | `craft`                   | Queue hand crafting                                       | player |
| [`shoot_at`](#shoot_at)                               | `shoot_at`                | Shoot toward a position                                   | player |
| [`get_action_status`](#get_action_status)             | `action_status`           | Read the state of an action                               | player |
| [`cancel_action`](#cancel_action)                     | `cancel_action`           | Stop the running action                                   | player |
| [`preflight_action`](#preflight_action)               | `preflight_action`        | Check a placement or a pickup without doing it            | player |
| [`place_entity`](#place_entity)                       | `place_entity`            | Build one entity from the inventory                       | player |
| [`transfer_items`](#transfer_items)                   | `transfer_items`          | Move items to or from an entity                           | player |
| [`configure_entity`](#configure_entity)               | `configure_entity`        | Set a recipe, direction, station name or control behavior | player |
| [`mine_entity`](#mine_entity)                         | `mine_entity`             | Mine a resource or pick up a structure                    | player |
| [`deconstruct_entity`](#deconstruct_entity)           | `deconstruct_entity`      | Mark an entity for deconstruction, then mine it           | player |
| [`list_prototypes`](#list_prototypes)                 | `prototypes`              | List loaded prototypes                                    | read   |
| [`list_recipes`](#list_recipes)                       | `recipes`                 | List recipes with ingredients and products                | read   |
| [`research`](#research)                               | `research`                | Read research and queue a technology                      | write  |
| [`production_stats`](#production_stats)               | `production_stats`        | Read per-surface production and consumption flow counts   | read   |
| [`attention`](#attention)                             | `attention`               | Compact, attention-focused perception of the base         | read   |
| [`plan_production`](#plan_production)                 | `plan_production`         | Plan production of an item at a rate, read-only           | read   |
| [`find_recipes`](#find_recipes)                       | `find_recipes`            | Find recipes by name, product or ingredient               | read   |
| [`recipe_machines`](#recipe_machines)                 | `recipe_machines`         | Machines that can run a recipe                            | read   |
| [`recipe_details`](#recipe_details)                   | `recipe_details`          | One recipe's full data, with per-minute rates             | read   |
| [`game_reference`](#game_reference)                   | `game_reference`          | The game's own prototype data, cached per mod set         | read   |
| [`production_sample`](#production_sample)             | `production_sample`       | Sample production/consumption flow over a window          | read   |
| [`belt_route`](#belt_route)                           | `belt_route`              | A straight-line belt route between two positions          | read   |
| [`make_blueprint`](#make_blueprint)                   | `make_blueprint`          | Create a blueprint job                                    | write  |
| [`prepare_blueprint`](#prepare_blueprint)             | `prepare_blueprint`       | Resolve a blueprint job into a ready record               | write  |
| [`deploy_ghosts`](#deploy_ghosts)                     | `deploy_ghosts`           | Place a prepared blueprint job as ghosts                  | write  |
| [`inspect_job`](#inspect_job)                         | `inspect_job`             | Inspect a blueprint job's state                           | read   |
| [`factory_history`](#factory_history)                 | `factory_history`         | The last blueprint jobs, newest first                     | read   |
| [`trains`](#trains)                                   | `trains`                  | List trains and change one                                | write  |
| [`blueprint_catalog`](#blueprint_catalog)             | `blueprint_catalog`       | List blueprints and books                                 | read   |
| [`capture_blueprint`](#capture_blueprint)             | `blueprint_capture`       | Make a blueprint of an area                               | write  |
| [`import_blueprint`](#import_blueprint)               | `blueprint_import`        | Store a blueprint string                                  | write  |
| [`export_blueprint`](#export_blueprint)               | `blueprint_export`        | Get the string of a blueprint                             | read   |
| [`inspect_blueprint`](#inspect_blueprint)             | `blueprint_inspect`       | Summarise a blueprint                                     | read   |
| [`find_sites`](#find_sites)                           | `find_sites`              | Find free spots for a blueprint                           | read   |
| [`create_plan`](#create_plan)                         | `plan_create`             | Freeze blueprint placements as a plan                     | write  |
| [`inspect_plan`](#inspect_plan)                       | `plan_inspect`            | Read a plan                                               | read   |
| [`preview_plan`](#preview_plan)                       | `plan_preview`            | Draw the footprints of a plan                             | read   |
| [`apply_plan`](#apply_plan)                           | `plan_apply`              | Place a plan as ghosts                                    | write  |
| [`request_camera_shot`](#request_camera_shot)         | `camera_shot`             | Ask a player's client for a screenshot                    | player |
| [`server_status`](#server_status)                     | `server_status`           | Read server status and difficulty                         | read   |
| [`performance_metrics`](#performance_metrics)         | `performance_metrics`     | Read UPS, game speed and tick pause state                 | read   |
| [`memory_metrics`](#memory_metrics)                   | `memory_metrics`          | Read surface chunks, research queues and host RSS         | read   |
| [`entity_metrics`](#entity_metrics)                   | `entity_metrics`          | Read a per-surface entity census                          | read   |
| [`health`](#health)                                   | `health`                  | Runs the mod.s built-in checks                            | read   |
| [`execute_command`](#execute_command)                 | `execute_command`         | Run a console command                                     | admin  |
| [`set_game_speed`](#set_game_speed)                   | `set_game_speed`          | Set the game speed, clamped to 0.01 to 1000               | admin  |
| [`set_tick_paused`](#set_tick_paused)                 | `set_tick_paused`         | Pause or resume the game tick                             | admin  |
| [`save_game`](#save_game)                             | `save_game`               | Save the game                                             | write  |
| [`execute_lua`](#execute_lua)                         | none                      | Run arbitrary Lua                                         | admin  |
| [`register_agent`](#register_agent)                   | `register_agent`          | Register an agent and its allowed players                 | agent  |
| [`fluid_ports`](#fluid_ports)                         | `fluid_ports`             | Read a fluid recipe's ports and a machine's fluidbox      | read   |
| [`compile_chemical_cell`](#compile_chemical_cell)     | `compile_chemical_cell`   | Compile a rate-sized chemical cell                        | write  |
| [`test_chemical_cell`](#test_chemical_cell)           | `test_chemical_cell`      | Test a chemical cell for unlocks and sinks                | read   |
| [`prepare_chemical_cell`](#prepare_chemical_cell)     | `prepare_chemical_cell`   | Prepare a tested chemical cell for placement              | read   |
| [`register_region`](#register_region)                 | `register_region`         | Register a named region with targets                      | write  |
| [`read_memory`](#read_memory)                         | `read_memory`             | Read the world memory store                               | read   |
| [`write_memory`](#write_memory)                       | `write_memory`            | Write one world memory entry                              | write  |
| [`world_overview`](#world_overview)                   | `world_overview`          | List registered regions                                   | read   |
| [`region_scan`](#region_scan)                         | `region_scan`             | Scan a region: counts and target production               | read   |
| [`events_since`](#events_since)                       | `events_since`            | List recorded events after an id                          | read   |
| [`trace_shortage`](#trace_shortage)                   | `trace_shortage`          | Trace a shortage in a region                              | read   |
| [`compile_production_line`](#compile_production_line) | `compile_production_line` | Compile a production line record                          | write  |
| [`regional_route`](#regional_route)                   | `regional_route`          | Route between two points                                  | read   |
| [`simulate_line`](#simulate_line)                     | `simulate_line`           | Simulate a production line                                | read   |
| [`prepare_validated_line`](#prepare_validated_line)   | `prepare_validated_line`  | Prepare a validated line for placement                    | read   |
| [`list_prompts`](#list_prompts)                       | none                      | List every prompt, with scope and description             | read   |
| [`get_prompt`](#get_prompt)                           | none                      | Return one prompt's static text                           | read   |
| [`list_skills`](#list_skills)                         | none                      | List every skill, with its description                    | read   |
| [`get_skill`](#get_skill)                             | none                      | Return one file from a skill                              | read   |

## Discovery

### `list_prompts`

**operation**: none

**scope**: **read**

Lists every prompt, sorted by name: `name`, `scope` and `description`
(the `Scope: …` prefixed text). Reads the Python registry only, so it
works with the game offline. Takes no parameters.

### `get_prompt`

**operation**: none

**scope**: **read**

Returns one prompt's static text, by `name`. Unknown name → error
listing the known prompts. Reads the Python registry only.

### `list_skills`

**operation**: none

**scope**: **read**

Lists every skill in `MCP_SKILLS_DIR`, with its frontmatter
`description`. Unset or missing directory → empty list. Reads files
from disk on each call, so edits show up without a restart.

### `get_skill`

**operation**: none

**scope**: **read**

Returns one file from a skill: `SKILL.md`, `tool_rules/<tool>.md` or
`task_optimizations/<name>.md`, by `name` and `path` (default
`SKILL.md`). `..` segments are rejected: `path` must stay inside the
skill directory. Unknown skill or file → error listing the known
ones.

## Connection and World

### `automatron_ping`

**operation**: **ping**

**scope**: **read**

Checks the connection and reports what the mod supports.

Takes no parameters.

Returns `version` (the mod version), `factorio_version` (the version of the `base` mod),
`connected_players` (a count) and `capabilities` (the sorted names of every operation
the mod accepts).

### `get_world`

**operation**: **world**

**scope**: **read**

Describes the game as a whole.

Takes no parameters.

Returns `surfaces`, `players`, `forces` (a list of names), `game_speed` and `tick`.

- Each surface has `name`, `index`, `platform` (true for a space platform) and `sandbox`
  (true when the name contains `bpsb`).
- Each player has `name`, `index`, `connected`, `surface` and `position`.

### `observe`

**operation**: **observe**

**scope**: **read**

Lists the entities in a box or in a circle.

| Parameter  | Type            | Default  | Description                                                                   |
| ---------- | --------------- | -------- | ----------------------------------------------------------------------------- |
| `surface`  | string          | `nauvis` | Surface to search                                                             |
| `area`     | object          | unset    | Box to search. When set, `position` and `radius` are ignored.                 |
| `position` | object          | unset    | Centre of the circle. Unset means the position of the engineer.               |
| `radius`   | number          | `32`     | Radius of the circle in tiles                                                 |
| `names`    | list of strings | unset    | Only entities with these prototype names                                      |
| `types`    | list of strings | unset    | Only entities with these prototype types                                      |
| `statuses` | list of strings | unset    | Only entities with these statuses. See [Entity Statuses](../mod/statuses.md). |
| `detailed` | boolean         | `false`  | Return detailed entity records                                                |
| `compact`  | boolean         | `false`  | Return `groups` of `[x, y]` positions by name instead of entity records       |
| `offset`   | integer         | `0`      | Entities to skip                                                              |
| `limit`    | integer         | `100`    | Page size, at most 1000                                                       |

Returns `surface`, `entities`, `total` and `next_offset`. Each entity is an
[entity record](../mod/api.md#entity-records), except that `observe` records
omit `surface` (it is the result's `surface`), `quality` when it is `normal`,
and `direction` when it is 0 (north).

With `compact`, the result has `groups` instead of `entities`: one entry per
prototype name, with `positions` as `[x, y]` pairs and `unit_numbers`
(parallel to `positions`) when every entry in the group has one. It leaves
out `force`, `direction`, `quality`, `status` and all detailed data, so it
suits large-scale scans; call again without `compact` to drill into a
position.

- Entities are in engine order: the engine's spatial index walk, stable
  for a given set of entities but neither distance from the search
  position nor creation order, and not documented by the API. Pages
  follow that same order.
- The search covers every force, so it also returns resources, trees and enemies.
- The tool always sends `surface`. Name the surface when the engineer is not on Nauvis.

Errors: `Unknown surface`, `Invalid pagination`.

### `vision`

**operation**: **vision**

**scope**: **read**

Read a text map of tiles around a position. One glyph per tile:
`?` uncharted chunk, `w` water, `i` inserter, `c` chest, `r` rail,
`S` signal, `B` belt, `M` assembling machine, `D` mining drill or
furnace, `T` tree, `E` enemy, `G` ghost, `.` empty land. Rows are
north-to-south strings; the default size is 48 tiles, clamped to 96. The
agent zooms in, it does not dump the whole map.

Takes `x`, `y`, optional `size`, `surface` and `force`.

### `inspect_entity`

**operation**: **inspect_entity**

**scope**: **read**

Returns the detailed record of one entity.

| Parameter     | Type    | Default  | Description                                     |
| ------------- | ------- | -------- | ----------------------------------------------- |
| `unit_number` | integer | unset    | Unit number of the entity                       |
| `name`        | string  | unset    | Prototype name, used together with `position`   |
| `position`    | object  | unset    | Position, used together with `name`             |
| `surface`     | string  | `nauvis` | Surface for the lookup by `name` and `position` |

Returns a detailed [entity record](../mod/api.md#entity-records), which includes every
inventory of the entity with its index.

- No reach is needed.
- `unit_number` wins. When it no longer resolves, `name` and `position` are used if both
  are given.

Errors: `unit_number or name/position is required`, `Entity no longer exists`,
`Unknown surface`.

### `inspect_flow`

**operation**: **inspect_flow**

**scope**: **read**

Reads what moves through one entity: its belt lanes, its fluid ports and, for
an underground belt, its partner.

| Parameter     | Type    | Default  | Description                                   |
| ------------- | ------- | -------- | --------------------------------------------- |
| `unit_number` | integer | unset    | Unit number of the entity                     |
| `name`        | string  | unset    | Prototype name, used together with `position` |
| `position`    | object  | unset    | Position, used together with `name`           |
| `surface`     | string  | `nauvis` | Surface of the entity                         |

Returns `tick`, `entity` (a basic entity record), `transport`, `fluids` and
`underground`. See [Flow Records](../mod/api.md#flow-records).

- Every selector that is given must still match the entity. A unit number is never
  answered with a different entity that now stands at the same position.
- The tool always sends `surface`, and the call fails when the entity is on another
  surface. Name the surface when the entity is not on Nauvis.

Errors: `Flow target unit no longer matches`, `Flow target is on another surface`,
`Flow target name no longer matches`, `Flow target position no longer matches`, and the
errors of `inspect_entity`.

## Engineer

### `get_player_status`

**operation**: **player_status**

**scope**: **player**

Reads the engineer.

Takes no parameters.

Returns `unit_number`, `surface`, `position`, `name_tag`, `color`, `health`, `inventory`
(the contents of the main inventory), `crafting_queue`, `action`, `last_action`, and
`attributes` — the research-modifiable attributes (crafting, mining and running speed
modifiers, effective crafting speed, health, reach, build and pickup bonuses, inventory
slot and trash slot counts), read from the engineer's force.

- `action` is the running action with `id`, `type` and `status`. It is absent when the
  engineer is idle.
- `last_action` is the action that finished last, with `id`, `type`, `status` and
  `detail`.

### `respawn_player`

**operation**: **respawn_player**

**scope**: **player**

Creates a new engineer when the current one is dead or missing.

Takes no parameters.

Returns `respawned`, `unit_number`, `surface` and `position`. `respawned` is `false`
when the engineer is alive, and then nothing changes.

- The mod respawns a dead engineer by itself after 300 ticks. This tool skips the wait.
- The new engineer appears near the spawn point of the `player` force with an empty
  inventory. The mod does not touch the corpse or its items.

Errors: `Player force or spawn surface is unavailable`,
`No free space for the AI character near spawn` or `Could not create AI character`, each
followed by `; automatic retry in 60 game ticks`.

### `rename_player`

**operation**: **rename_player**

**scope**: **player**

Renames the AI engineer. The name is stored in the save and re-applied
to every new engineer, so it survives respawns.

Takes `name` (a non-empty string of at most 40 characters).

Returns `name`.

The same rename is available in-game as `/automatron name <name>`.

### `set_player_color`

**operation**: **set_player_color**

**scope**: **player**

Sets the AI engineer's color. The color is stored in the save and
re-applied to every new engineer, so it survives respawns.

Takes `r`, `g` and `b`, each a number between 0 and 255. The default
color is dark gray `{r: 38, g: 38, b: 38}`.

Returns `color`.

The same change is available in-game as `/automatron color <r> <g> <b>`.

### `move_to`

**operation**: **move_to**

**scope**: **player**

Walks the engineer to a position along a path from the engine's pathfinder.

| Parameter | Type   | Default  | Description                                   |
| --------- | ------ | -------- | --------------------------------------------- |
| `x`       | number | required | Goal x                                        |
| `y`       | number | required | Goal y                                        |
| `surface` | string | unset    | Must be the engineer's surface when set       |
| `within`  | number | `0.5`    | Distance from the goal that counts as arrived |
| `timeout` | number | `120`    | Seconds of game time before the action fails  |

Returns `action_id` and `status` (`running`).

- The engineer walks. It never teleports and never changes surface.
- `get_action_status` reports a `progress` object for a move. See
  [Move Progress](../mod/api.md#move-progress).
- The action fails with the detail `No path`, `Pathfinder is busy` or
  `Action time elapsed`.

Errors: `Movement cannot teleport between surfaces`,
`Another action is running; inspect or cancel it first`,
`goal is outside map bounds or not numeric`,
`within must be positive and in map bounds`,
`timeout must be a positive bounded number of seconds`.

### `craft`

**operation**: **craft**

**scope**: **player**

Queues hand crafting with the engineer's own ingredients.

| Parameter | Type    | Default  | Description                                                       |
| --------- | ------- | -------- | ----------------------------------------------------------------- |
| `recipe`  | string  | required | Recipe name. The recipe must be enabled for the engineer's force. |
| `count`   | integer | `1`      | Number of crafts                                                  |
| `quality` | string  | unset    | Quality to craft                                                  |

Returns `action_id` and `queued`, the number of crafts the engine accepted. `queued` is
lower than `count` when the ingredients run short.

- The action succeeds when the crafting queue is empty.
- The tool has no `timeout`, so the action fails with the detail `Action time elapsed`
  after 120 seconds of game time. The crafts that are queued keep running. For a long
  job, watch `crafting_queue` in `get_player_status`.
- While the craft action runs, `cancel_action` empties the queue and returns the
  ingredients.

Errors: `Recipe is unavailable`, `count must be a positive integer`,
`Missing crafting ingredients`, `Another action is running`.

### `shoot_at`

**operation**: **shoot_at**

**scope**: **player**

Fires the engineer's weapon toward a position for a short time.

| Parameter  | Type   | Default  | Description                                  |
| ---------- | ------ | -------- | -------------------------------------------- |
| `position` | object | required | Position to shoot at                         |
| `seconds`  | number | `2`      | Duration in seconds of game time, at most 30 |

Returns `action_id` and `status` (`running`).

- On every tick the mod sets the engineer's shooting state to `shooting_enemies` at
  `position`. The engine fires the equipped weapon and uses real ammunition.
- When the time is up the action ends as `succeeded` with the detail
  `Action time elapsed`.

Errors: `Another action is running; inspect or cancel it first`.

### `get_action_status`

**operation**: **action_status**

**scope**: **player**

Reports how an action is going or how it ended.

| Parameter   | Type   | Default | Description                                                                            |
| ----------- | ------ | ------- | -------------------------------------------------------------------------------------- |
| `action_id` | string | unset   | Action to look up. Unset means the running action, or else the one that finished last. |

Returns `action_id`, `type`, `status`, `detail`, `started_tick`, `finished_tick` and,
for a move, `progress`. See [Actions](../mod/api.md#actions).

- `status` is `running`, `succeeded`, `failed` or `cancelled`.
- The mod remembers the running action and the one that finished last. Any other ID
  returns only `status` with the value `unknown`.

### `cancel_action`

**operation**: **cancel_action**

**scope**: **player**

Stops whatever the engineer is doing.

Takes no parameters.

Returns `status` (`cancelled`).

- Walking, mining and shooting stop at once. A craft action also has its whole crafting
  queue cancelled, which returns the ingredients.
- Calling it with no action running changes nothing.

## Building and Items

### `preflight_action`

**operation**: **preflight_action**

**scope**: **player**

Checks whether a placement or a pickup would work right now, without moving
the engineer or spending anything.

| Parameter          | Type              | Default  | Description                                                                          |
| ------------------ | ----------------- | -------- | ------------------------------------------------------------------------------------ |
| `kind`             | string            | required | `place` or `pickup`                                                                  |
| `item`             | string            | required | Item to place or to take                                                             |
| `position`         | object            | unset    | For `place`, where to build. For `pickup`, the position of the source entity.        |
| `direction`        | integer           | `0`      | For `place`, the direction of the entity, 0 to 15                                    |
| `underground_type` | string            | unset    | For `place`, `input` or `output` for an underground belt                             |
| `quality`          | string            | `normal` | Quality of the item                                                                  |
| `count`            | integer           | `1`      | For `pickup`, the number of items wanted                                             |
| `inventory`        | string or integer | unset    | For `pickup`, the source inventory. Unset means the main inventory of the entity.    |
| `unit_number`      | integer           | unset    | For `pickup`, the source entity                                                      |
| `name`             | string            | unset    | For `pickup`, the prototype name of the source entity, used together with `position` |
| `surface`          | string            | unset    | Surface the caller expects the engineer to be on                                     |
| `stand_position`   | object            | unset    | A spot to evaluate as a place to stand                                               |

Returns `can_now`, `reason`, `tick`, `surface`, `checks` and `candidate`. A pickup adds
`transferable`, `partial` and `capacity_is_estimate`. See
[Preflight Results](../mod/api.md#preflight-results).

- `can_now` is `true` only when `reason` is `ok`.
- A pickup needs `unit_number`, or `name` together with `position`.
- `candidate` is present when `stand_position` is given. It says whether the engineer
  could stand there and whether the target would be in reach from there. No path is
  checked.

Errors: `Invalid count`, `Invalid unit_number`,
`unit_number or name/position is required`, and the validation errors of `place_entity`.

### `place_entity`

**operation**: **place_entity**

**scope**: **player**

Builds one entity from an item in the engineer's inventory.

| Parameter          | Type    | Default  | Description                                                              |
| ------------------ | ------- | -------- | ------------------------------------------------------------------------ |
| `item`             | string  | required | Item to place. The entity that is built is the place result of the item. |
| `position`         | object  | required | Where to build                                                           |
| `direction`        | integer | `0`      | Direction of the entity, 0 to 15                                         |
| `quality`          | string  | `normal` | Quality of the item and of the entity                                    |
| `underground_type` | string  | unset    | `input` or `output` for an underground belt                              |

Returns `unit_number`, `name`, `position` and `quality` of the new entity.

- Any item with a place result works. The engine decides whether the spot is free.
- One item leaves the inventory. It comes back when the engine refuses the placement.
- The position must be within build reach and no action may be running.
- Tiles, wires and whole layouts go through [construction plans](#construction-plans).

Errors: `Unknown item prototype`,
`Item does not place an entity; use native blueprints for tiles`,
`position is outside map bounds or not numeric`, `Invalid direction`,
`Another action is running`, `Item is missing from the AI inventory`,
`Placement is blocked`, `Position is outside building reach`,
`Placement failed; item returned`.

### `transfer_items`

**operation**: **transfer_items**

**scope**: **player**

Moves items between the engineer's main inventory and an entity within
reach.

| Parameter     | Type              | Default  | Description                                                                                             |
| ------------- | ----------------- | -------- | ------------------------------------------------------------------------------------------------------- |
| `item`        | string            | required | Item name                                                                                               |
| `count`       | integer           | required | Number of items, a positive integer                                                                     |
| `direction`   | string            | required | `to_entity` or `from_entity`                                                                            |
| `unit_number` | integer           | unset    | Target entity                                                                                           |
| `name`        | string            | unset    | Prototype name of the target                                                                            |
| `position`    | object            | unset    | Position of the target                                                                                  |
| `surface`     | string            | unset    | Surface the caller expects the engineer to be on                                                        |
| `inventory`   | string or integer | unset    | Inventory of the entity: a numeric index or a `defines.inventory` name. Unset means its main inventory. |
| `quality`     | string            | `normal` | Quality of the items                                                                                    |

Returns `transferred`, `source_count` and `destination_count`. The two counts say how
many of that item each side holds after the transfer.

- Give `unit_number`, or `position` with an optional `name`. With a unit number, `name`
  and `position` must match that entity when they are given.
- Fewer items move when the source runs out or the destination fills up. Items that do
  not fit go back to the source.
- `inspect_entity` lists the inventories of an entity with their indexes and names.

Errors: `Another action is running`, `Target no longer exists`,
`Target is on another surface`, `Target is outside interaction reach`,
`No main inventory`, `Unknown inventory index`, `This entity has no such inventory`,
`Invalid count`, `Invalid unit_number`, `unit_number or name/position is required`.

### `configure_entity`

**operation**: **configure_entity**

**scope**: **player**

Changes the settings of an entity within reach that belongs to the
engineer's force.

| Parameter            | Type    | Default | Description                                                             |
| -------------------- | ------- | ------- | ----------------------------------------------------------------------- |
| `unit_number`        | integer | unset   | Target entity                                                           |
| `name`               | string  | unset   | Prototype name, used together with `position`                           |
| `position`           | object  | unset   | Position of the target                                                  |
| `surface`            | string  | unset   | Surface for the lookup by position. Unset means the engineer's surface. |
| `recipe`             | string  | unset   | Recipe to set on a crafting machine                                     |
| `rotate`             | boolean | `false` | Rotate the entity one step                                              |
| `direction`          | integer | unset   | Direction to set                                                        |
| `station_name`       | string  | unset   | New name for a train stop                                               |
| `control_parameters` | object  | unset   | Value to assign to the `parameters` of the entity's control behavior    |

Returns `name`, `position` and `direction` of the entity after the changes.

- Every setting is optional. The ones that are given apply in the order of the table.

Errors: `Target no longer exists`, `Target is on another surface`,
`Target is outside interaction reach`, `Cannot configure another force's entity`,
`Target is not a station`, `Entity has no control behavior`.

### `mine_entity`

**operation**: **mine_entity**

**scope**: **player**

Mines a resource or picks up a structure by hand, at the engine's mining
speed.

| Parameter     | Type    | Default | Description                                                             |
| ------------- | ------- | ------- | ----------------------------------------------------------------------- |
| `unit_number` | integer | unset   | Unit number of the target                                               |
| `name`        | string  | unset   | Prototype name, used together with `position`                           |
| `position`    | object  | unset   | Position of the target                                                  |
| `surface`     | string  | unset   | Surface for the lookup by position. Unset means the engineer's surface. |
| `count`       | integer | `1`     | Items to gain before the action succeeds                                |
| `timeout`     | number  | `120`   | Seconds of game time before the action fails                            |

Returns `action_id` and `status` (`running`).

- The target must be within reach, on the engineer's surface, and belong to the
  engineer's force or to `neutral`.
- With `position` alone, an entity that is not a resource is chosen before a resource at
  the same spot.
- The action succeeds when the main inventory holds `count` more items than at the
  start, or when the target is gone. It fails with the detail
  `Target moved out of reach` or `Action time elapsed`.

Errors: `Target no longer exists`, `Target is on another surface`,
`Target is outside interaction reach`, `Cannot mine another force's entity`,
`Another action is running; inspect or cancel it first`.

### `deconstruct_entity`

**operation**: **deconstruct_entity**

**scope**: **player**

Marks the target for deconstruction when the engine allows it, then mines
it for real.

| Parameter     | Type    | Default | Description                                                             |
| ------------- | ------- | ------- | ----------------------------------------------------------------------- |
| `unit_number` | integer | unset   | Unit number of the target                                               |
| `name`        | string  | unset   | Prototype name, used together with `position`                           |
| `position`    | object  | unset   | Position of the target                                                  |
| `surface`     | string  | unset   | Surface for the lookup by position. Unset means the engineer's surface. |
| `count`       | integer | `1`     | Items to gain before the action succeeds                                |
| `timeout`     | number  | `120`   | Seconds of game time before the action fails                            |

Returns `action_id`, `status` (`running`) and `marked_for_deconstruction`
(`true` when the mark was set).

- Works on minable wrecks such as `crash-site-spaceship` that carry the
  `not-deconstructable` flag: the mark is skipped and the mine still runs.
- The action cancels if the deconstruction mark disappears during mining.

Errors: `Target no longer exists`, `Target is on another surface`,
`Target is outside interaction reach`, `Cannot deconstruct another force's entity`,
`Target cannot be deconstructed`, `Another action is running; inspect or cancel
it first`.

## Prototypes, Recipes and Research

### `list_prototypes`

**operation**: **prototypes**

**scope**: **read**

Lists the prototypes the game has loaded, from the base game and from every
mod.

| Parameter | Type    | Default  | Description                                        |
| --------- | ------- | -------- | -------------------------------------------------- |
| `kind`    | string  | `entity` | `entity`, `item`, `recipe`, `technology` or `tile` |
| `query`   | string  | unset    | Case-sensitive substring of the prototype name     |
| `offset`  | integer | `0`      | Prototypes to skip                                 |
| `limit`   | integer | `100`    | Page size, at most 1000                            |

Returns `prototypes`, `total` and `next_offset`. Each prototype has `name`, and `type`
and `collision_box` where the kind has them. The list is sorted by name.

### `list_recipes`

**operation**: **recipes**

**scope**: **read**

Lists the recipes of the engineer's force with what they need and what they
make.

| Parameter        | Type    | Default | Description                                        |
| ---------------- | ------- | ------- | -------------------------------------------------- |
| `query`          | string  | unset   | Case-sensitive substring of the recipe name        |
| `include_locked` | boolean | `false` | Include recipes that are not enabled for the force |
| `offset`         | integer | `0`     | Recipes to skip                                    |
| `limit`          | integer | `50`    | Page size, at most 500                             |

Returns `recipes`, `total` and `next_offset`. Each recipe has `name`, `enabled`,
`categories`, `energy`, `ingredients` and `products`. The list is sorted by name.

### `research`

**operation**: **research**

**scope**: **write**

Reads the research state of a force and can queue a technology.

| Parameter | Type   | Default  | Description                             |
| --------- | ------ | -------- | --------------------------------------- |
| `start`   | string | unset    | Technology to add to the research queue |
| `force`   | string | `player` | Force to read and to change             |

Returns `current` (the technology being researched), `progress` (from 0 to 1) and
`available` (the sorted names of the technologies that are enabled, not researched and
have every prerequisite researched).

Errors: `Research could not be queued`.

### `research_status`

**operation**: **research_status**

**scope**: **read**

Reports what is being researched, the research queue, and what can
be researched now. `available` lists researchable technologies
worst-first by cost. `triggers` lists unresearched craft-item
research triggers with `done` (crafted by anyone on the force)
against `need`. When `technology` is given, returns that
technology's cost, prerequisites, unlocks, unmet blockers and its
`trigger` (if it is a craft-item trigger).

| Parameter    | Type   | Default | Description                                       |
| ------------ | ------ | ------- | ------------------------------------------------- |
| `force`      | string | unset   | Force to read. Unset means the engineer's force.  |
| `technology` | string | unset   | One technology's cost, prerequisites and blockers |

Returns `current`, `progress` (from 0 to 1), `queue`, `available`
and `triggers` (and `technology` when given).

### `production_stats`

**operation**: **production_stats**

**scope**: **read**

Reads per-surface production and consumption flow counts for one item.

| Parameter | Type   | Default  | Description                                                                                                                                                                                                                                           |
| --------- | ------ | -------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `item`    | string | required | Item name to measure                                                                                                                                                                                                                                  |
| `force`   | string | unset    | Force to measure. Unset means the engineer's force.                                                                                                                                                                                                   |
| `surface` | string | unset    | Surface to measure. Unset means the engineer's surface.                                                                                                                                                                                               |
| `window`  | string | unset    | `5s`, `1m`, `5m`, `1h` or `10h` (or a tick count). With a window, the result also carries `delta_produced` / `delta_consumed` against the stored baseline, `window_ticks`, `baseline_tick` and `deficit` (consumed more than produced in the window). |

Returns `produced` (the input count), `consumed` (the output count), the
`item` and `surface`, and the current `tick`.

### `list_platforms`

**operation**: **list_platforms**

**scope**: **read**

Lists every space platform: `name`, `state`, `position`, `speed`,
`damage` (damaged tiles), `hub_stocks`, `unit_number` and `surface_index`.

Returns `platforms` and `total`.

### `attention`

**operation**: **attention**

**scope**: **read**

Compact, attention-focused perception: machine status summary, nearest-first
action list, power grid health, research state, game phase, and ghost and
deconstruction counts.

| Parameter    | Type    | Default | Description                                                                                                                                                    |
| ------------ | ------- | ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `surface`    | string  | unset   | Surface to scan. Unset means the engineer's surface.                                                                                                           |
| `force`      | string  | unset   | Force to scan. Unset means the engineer's force.                                                                                                               |
| `position`   | object  | unset   | Centre of the scan. Unset means the engineer.                                                                                                                  |
| `radius`     | number  | unset   | Only scan entities within this radius.                                                                                                                         |
| `limit`      | integer | `20`    | Maximum action entries to return                                                                                                                               |
| `scan_cap`   | integer | `2500`  | Maximum entities to scan                                                                                                                                       |
| `initiative` | boolean | `false` | Also return `research.queueable` (queueable research with cost, cheapest first), `research.labs` and `buildable_ghosts` (nearby ghosts the engineer can build) |

Returns `summary` (counts by type and status), `attention` (entities needing
action, nearest first), `power` (grid health), `research`, `phase`, and the
`ghosts` and `deconstruction` counts. With `initiative` set, `research` also
carries `queueable` and `labs`, and the result carries `buildable_ghosts`.

### `plan_production`

**operation**: **plan_production**

**scope**: **read**

Read-only in-mod production planner.

| Parameter | Type   | Default  | Description                                          |
| --------- | ------ | -------- | ---------------------------------------------------- |
| `item`    | string | required | Item to plan                                         |
| `rate`    | number | `10`     | Desired production rate, items per minute            |
| `force`   | string | unset    | Force to plan for. Unset means the engineer's force. |

Returns a dependency `tree` (recipes, machines and rate-based machine counts),
the `research` path that is still missing, any `blockers`, and `feasible`.

### `find_recipes`

**operation**: **find_recipes**

**scope**: **read**

Finds recipes whose name, product or ingredient matches `query`, optionally
filtered by `category`. Locked recipes stay hidden unless `include_locked`
is set.

| Parameter        | Type    | Default | Description                                         |
| ---------------- | ------- | ------- | --------------------------------------------------- |
| `query`          | string  | unset   | Substring of the recipe name, product or ingredient |
| `category`       | string  | unset   | Only recipes in this category                       |
| `force`          | string  | unset   | Force to read. Unset means the engineer's force.    |
| `include_locked` | boolean | `false` | Include recipes that are not enabled for the force  |
| `offset`         | integer | `0`     | Recipes to skip                                     |
| `limit`          | integer | `50`    | Page size, at most 500                              |

Returns `recipes`, `total` and `next_offset`, sorted by name.

### `recipe_machines`

**operation**: **recipe_machines**

**scope**: **read**

Lists the machines that can run a recipe, slowest first.

| Parameter | Type   | Default  | Description                                      |
| --------- | ------ | -------- | ------------------------------------------------ |
| `recipe`  | string | required | Recipe name                                      |
| `force`   | string | unset    | Force to read. Unset means the engineer's force. |

Returns `recipe`, `category` and `machines` (each with `name`, `crafting_speed`,
`module_slots`, `researched` and `category`).

### `recipe_details`

**operation**: **recipe_details**

**scope**: **read**

Returns one recipe's full data, with per-minute ingredient and product rates.

| Parameter | Type   | Default  | Description                                      |
| --------- | ------ | -------- | ------------------------------------------------ |
| `recipe`  | string | required | Recipe name                                      |
| `force`   | string | unset    | Force to read. Unset means the engineer's force. |

Returns `name`, `enabled`, `categories`, `energy`, `main_product`, `hidden`,
`requester`, and `ingredients` and `products` (each with `name`, `type`,
`count` and `per_minute`).

### `game_reference`

**operation**: **game_reference**

**scope**: **read**

Returns the game's own prototype data for the loaded mod set, cached per
mod set and rebuilt only when the mod set changes. `kind` is `entity`
(default), `item`, `recipe`, `technology`, `tile`, `fluid`, `module`,
`quality` or `planet`. Entities carry `mine_time`, `minable` and
`minable_results` (yield), `collision_box`, `crafting_speed`,
`module_slots`, `pollution` and `energy_source`; other kinds carry their
own fields (see the `game_reference` operation). Paginated like
`list_prototypes`.

| Parameter | Type    | Default  | Description                                    |
| --------- | ------- | -------- | ---------------------------------------------- |
| `kind`    | string  | `entity` | Kind of prototype data to return               |
| `query`   | string  | unset    | Case-sensitive substring of the prototype name |
| `offset`  | integer | `0`      | Entries to skip                                |
| `limit`   | integer | `100`    | Page size, at most 1000                        |

Returns `kind`, `entries`, `total` and `next_offset`.

### `production_sample`

**operation**: **production_sample**

**scope**: **read**

Samples production/consumption flow for an item over a window, returning the
delta since the last sample (stored as a baseline per force/surface/item).

| Parameter | Type   | Default  | Description                                             |
| --------- | ------ | -------- | ------------------------------------------------------- |
| `item`    | string | required | Item name to measure                                    |
| `force`   | string | unset    | Force to measure. Unset means the engineer's force.     |
| `surface` | string | unset    | Surface to measure. Unset means the engineer's surface. |
| `window`  | string | unset    | `5s`, `1m`, `5m`, `1h` or `10h`                         |

Returns `item`, `surface`, `produced`, `consumed`, `window_ticks`,
`baseline_tick` and `tick`.

### `belt_route`

**operation**: **belt_route**

**scope**: **read**

Returns a straight-line belt route between two positions, read-only: belt
segments and the underground-belt gaps needed to cross long stretches.

| Parameter       | Type   | Default  | Description                                  |
| --------------- | ------ | -------- | -------------------------------------------- |
| `from_position` | object | required | Start position                               |
| `to_position`   | object | required | End position                                 |
| `surface`       | string | unset    | Surface. Unset means the engineer's surface. |

Returns `from_position`, `to_position`, `length`, `segments` and `gaps`
(worst-first by gap size).

### `make_blueprint`

**operation**: **make_blueprint**

**scope**: **write**

Creates a blueprint job from a list of entity placements, stored in `storage`.

| Parameter  | Type   | Default  | Description          |
| ---------- | ------ | -------- | -------------------- |
| `name`     | string | required | Job name             |
| `entities` | array  | required | Entity placements    |
| `surface`  | string | unset    | Surface for the job  |
| `position` | object | unset    | Position for the job |

Returns `id`, `kind` and `state`.

### `prepare_blueprint`

**operation**: **prepare_blueprint**

**scope**: **write**

Resolves a blueprint job into a ready-to-deploy record.

| Parameter | Type    | Default  | Description   |
| --------- | ------- | -------- | ------------- |
| `job_id`  | integer | required | Job id        |
| `ref`     | string  | unset    | Blueprint ref |

Returns `id`, `kind`, `state` and `ref`.

### `deploy_ghosts`

**operation**: **deploy_ghosts**

**scope**: **write**

Places a prepared blueprint job as ghosts.

| Parameter  | Type    | Default  | Description          |
| ---------- | ------- | -------- | -------------------- |
| `job_id`   | integer | required | Job id               |
| `surface`  | string  | unset    | Surface to place on  |
| `position` | object  | unset    | Position to place at |

Returns `id`, `kind` and `state`.

### `inspect_job`

**operation**: **inspect_job**

**scope**: **read**

Inspects one blueprint job's state, steps and errors.

| Parameter | Type    | Default  | Description |
| --------- | ------- | -------- | ----------- |
| `job_id`  | integer | required | Job id      |

Returns `id`, `kind`, `state`, `tick`, `steps` and `errors`.

### `factory_history`

**operation**: **factory_history**

**scope**: **read**

Lists the last blueprint jobs, newest first.

| Parameter | Type    | Default | Description            |
| --------- | ------- | ------- | ---------------------- |
| `force`   | string  | unset   | Force to list for      |
| `limit`   | integer | `20`    | Maximum jobs to return |

Returns `jobs` (each with `id`, `kind`, `state` and `tick`).

## Trains

### `trains`

**operation**: **trains**

**scope**: **write**

Lists the trains of the `player` force and can change one of them.

| Parameter       | Type    | Default | Description                                       |
| --------------- | ------- | ------- | ------------------------------------------------- |
| `train_id`      | integer | unset   | Only this train. Required for any change.         |
| `surface`       | string  | unset   | Only trains on this surface                       |
| `manual_mode`   | boolean | unset   | Switch the train to manual or to automatic mode   |
| `schedule`      | object  | unset   | New schedule in Factorio's `TrainSchedule` format |
| `go_to_station` | integer | unset   | Index of the schedule record to head for          |

Returns `trains`. Each train has `id`, `state` (the engine's numeric train state),
`manual_mode`, `speed`, `schedule`, `group`, `station` (the name of the stop the train
is at) and `carriages` (basic [entity records](../mod/api.md#entity-records)).

- Changes apply in the order `manual_mode`, `schedule`, `go_to_station`.
- The tool does not act through the engineer. It works on any train of the force.

Errors: `An explicit train_id is required when modifying a train`.

## Blueprints

### `blueprint_catalog`

**operation**: **blueprint_catalog**

**scope**: **read**

Lists the blueprints and blueprint books the mod can reach.

| Parameter   | Type    | Default | Description                                                                    |
| ----------- | ------- | ------- | ------------------------------------------------------------------------------ |
| `ref`       | string  | unset   | List this record and everything inside it, instead of every source             |
| `query`     | string  | unset   | Case-insensitive substring of the label. A query always searches inside books. |
| `recursive` | boolean | `false` | Also list the contents of books                                                |
| `offset`    | integer | `0`     | Entries to skip                                                                |
| `limit`     | integer | `100`   | Page size, at most 1000                                                        |

Returns `blueprints`, `total` and `next_offset`. Each entry has `ref`, `label` and
`kind` (`blueprint` or `book`). A blueprint also has `entity_count`, `cost` and
`snap_to_grid`.

- Without `ref` the catalog covers the game blueprint library, the library and the main
  inventory of every player, and the blueprints stored by the mod.
- Entries are sorted by `ref` as text.
- The catalog only reads. It never changes a library record.

Errors: `Blueprint reference no longer exists`, `Reference is not a book`,
`Player no longer exists`.

### `capture_blueprint`

**operation**: **blueprint_capture**

**scope**: **write**

Makes a blueprint of what stands in an area and stores it in the mod.

| Parameter        | Type    | Default           | Description                                     |
| ---------------- | ------- | ----------------- | ----------------------------------------------- |
| `surface`        | string  | required          | Surface to capture from                         |
| `area`           | object  | required          | Box to capture                                  |
| `label`          | string  | `Captured layout` | Label of the new blueprint                      |
| `include_tiles`  | boolean | `false`           | Sets the engine's `always_include_tiles` option |
| `include_trains` | boolean | `false`           | Include trains                                  |

Returns the catalog entry of the new blueprint (`ref`, `label`, `kind`, `entity_count`,
`cost`, `snap_to_grid`) and `captured_entities`.

- Entities of the `player` force are captured with their modules and station names.
- The new blueprint gets a `stored/<slot>` reference.

Errors: `Unknown surface`.

### `import_blueprint`

**operation**: **blueprint_import**

**scope**: **write**

Stores a blueprint string in the mod.

| Parameter | Type   | Default  | Description                                           |
| --------- | ------ | -------- | ----------------------------------------------------- |
| `data`    | string | required | Exchange string of a blueprint or of a blueprint book |

Returns the catalog entry of the stored record, with a `stored/<slot>` reference.

Errors: `Invalid blueprint string`.

### `export_blueprint`

**operation**: **blueprint_export**

**scope**: **read**

Returns the exchange string of a blueprint or of a book.

| Parameter | Type   | Default  | Description         |
| --------- | ------ | -------- | ------------------- |
| `ref`     | string | required | Blueprint reference |

Returns `data`, the exchange string.

Errors: `Blueprint reference no longer exists`, `Reference is not a book`,
`Player no longer exists`.

### `inspect_blueprint`

**operation**: **blueprint_inspect**

**scope**: **read**

Summarises a blueprint.

| Parameter          | Type    | Default  | Description                              |
| ------------------ | ------- | -------- | ---------------------------------------- |
| `ref`              | string  | required | Blueprint reference                      |
| `include_entities` | boolean | `false`  | Add the full lists of entities and tiles |

Returns the catalog entry and adds `counts` (the number of entities per prototype name),
`stations` (the name, position and direction of each train stop) and `bounds` (the
footprint relative to the origin of the blueprint). With `include_entities` it also
returns `entities` and `tiles` in the engine's blueprint format. A book returns only its
catalog entry.

Errors: `Blueprint is empty`, and the reference errors of `export_blueprint`.

### `find_sites`

**operation**: **find_sites**

**scope**: **read**

Scans an area for spots where the footprint of a blueprint is free.

| Parameter         | Type    | Default  | Description                                   |
| ----------------- | ------- | -------- | --------------------------------------------- |
| `ref`             | string  | required | Reference of a blueprint, not of a book       |
| `surface`         | string  | required | Surface to scan                               |
| `area`            | object  | required | Area to scan                                  |
| `direction`       | integer | `0`      | Direction of the blueprint: 0, 4, 8 or 12     |
| `step`            | integer | `32`     | Grid spacing in tiles, at least 1             |
| `allow_resources` | boolean | `false`  | Accept footprints that cover resources        |
| `offset`          | integer | `0`      | Grid points to skip                           |
| `limit`           | integer | `200`    | Grid points to test in one call, at most 1000 |

Returns `sites`, `scanned`, `total_grid_points`, `next_offset` and `note`. Each site has
`position`, `bounds`, and the counts `trees` and `resources` inside the footprint.

- A grid point qualifies when its footprint holds no entity of the `player` force, no
  water tile and no cliff, and no resource unless `allow_resources` is set.
- `offset` and `limit` count grid points, not sites. Follow `next_offset` to cover the
  whole area.
- The scan only screens terrain. It does not check rail connections, grid alignment or
  power.

Errors: `Invalid search grid`, `Blueprint direction must be 0, 4, 8 or 12`,
`Blueprint is empty`, `Unknown surface`.

## Construction Plans

A plan is an ordered list of blueprints with positions. It is created, previewed and
then applied as ghosts, which the factory's own construction robots build.

### `create_plan`

**operation**: **plan_create**

**scope**: **write**

Freezes a list of blueprint placements as a plan. Nothing is built.

| Parameter    | Type            | Default             | Description                |
| ------------ | --------------- | ------------------- | -------------------------- |
| `surface`    | string          | required            | Surface the plan is for    |
| `components` | list of objects | required            | Placements, in build order |
| `label`      | string          | `Construction plan` | Label of the plan          |

Each component has `ref` (a blueprint, not a book), `position`, `direction` (0, 4, 8 or
12, with 0 as the default) and an optional `label`.

Returns the [plan record](../mod/api.md#plan-records) with its `id`.

- Every component blueprint is copied into the blueprints stored by the mod. Later
  changes to the original do not affect the plan.
- The plan belongs to the `player` force and starts with the status `draft`.

Errors: `Plan components are required`, `A blueprint reference is required`,
`A plan component must reference a blueprint, not a book`,
`Component position is required`, `Blueprint direction must be 0, 4, 8 or 12`,
`Blueprint is empty`, `Unknown surface`, and the reference errors of `export_blueprint`.

### `inspect_plan`

**operation**: **plan_inspect**

**scope**: **read**

Returns a stored plan.

| Parameter | Type   | Default  | Description                |
| --------- | ------ | -------- | -------------------------- |
| `plan_id` | string | required | Plan ID from `create_plan` |

Returns the [plan record](../mod/api.md#plan-records). After `apply_plan` its status is
`applied` and it has `applied_tick` and `created_ghosts`.

Errors: `Unknown plan`.

### `preview_plan`

**operation**: **plan_preview**

**scope**: **read**

Draws the footprint of every component of a plan in the game for a while.

| Parameter | Type    | Default  | Description                                         |
| --------- | ------- | -------- | --------------------------------------------------- |
| `plan_id` | string  | required | Plan ID                                             |
| `seconds` | integer | `60`     | How long the overlay stays, in seconds of game time |

Returns `plan_id`, `status` (`preview`), `created_ghosts` (0) and `note`.

- The overlay is a rectangle and a label for each component, visible to the force of the
  plan. It creates no ghosts and no entities.

Errors: `Unknown plan`.

### `apply_plan`

**operation**: **plan_apply**

**scope**: **write**

Places every component of a plan as ghosts.

| Parameter | Type   | Default  | Description      |
| --------- | ------ | -------- | ---------------- |
| `plan_id` | string | required | Plan ID          |
| `mode`    | string | required | Must be `ghosts` |

Returns `plan_id`, `status`, `created_ghosts` and `note`. `status` is `applied`, or
`already_applied` when the plan was applied before.

- Construction robots build the ghosts with real materials, as they do for any
  blueprint.
- Blueprints are placed in the normal build mode, which marks nothing for
  deconstruction.
- When a component creates no ghosts, the ghosts created so far are removed and the call
  fails.

Errors: `Unknown plan`,
`A component created no ghosts; placement may be blocked or already built`.

## Camera

### `request_camera_shot`

**operation**: **camera_shot**

**scope**: **player**

Asks the game client of a volunteering player to save a screenshot centred on
the engineer.

| Parameter          | Type    | Default | Description                                                                             |
| ------------------ | ------- | ------- | --------------------------------------------------------------------------------------- |
| `preset`           | string  | unset   | `detail`, `work`, `overview` or `survey`                                                |
| `resolution`       | string  | unset   | `WIDTHxHEIGHT`, from `320x180` to `1920x1080`                                           |
| `show_entity_info` | boolean | unset   | Show the Alt-mode icons. Unset means on for `detail` and `work` and off for the others. |

Returns `status` and `tick`. `status` is `queued`, `invalid`, `no-viewer`, `cooldown`,
`not-visible` or `disabled` (player scope off). See
[Remote Shots](../mod/api.md#remote-shots).

- A player must first click _Allow remote shots_ in the
  [camera panel](../mod/api.md#camera-panel). Without a volunteer the status is
  `no-viewer`.
- The game client of that player writes the PNG to
  `script-output/automatron_camera/latest.png` in its user data directory and replaces
  the previous shot. The tool does not return the image.
- With `preset` and `resolution` both unset, the shot uses the preset and the size saved
  in the volunteer's panel.
- The mod accepts one remote shot every 300 ticks.

## Metrics, Health and Control

### `server_status`

**operation**: **server_status**

**scope**: **read**

Reads server status: tick, pause, speed, players, mods, difficulty and evolution.

Takes no parameters.

Returns `tick`, `tick_paused`, `speed`, `connected_players`, `total_players`,
`factorio_version`, `active_mods` (a list of `name` and `version`), `save_name`
(always absent in Factorio 2.1), `difficulty`, `spoil_time_modifier`,
`technology_price_multiplier` and `evolution`. Every field read through a
`pcall`-guarded helper; a missing field is `null`, never an error.

### `performance_metrics`

**operation**: **performance_metrics**

**scope**: **read**

Reads UPS, game speed and tick pause state. UPS is ticks per wall-clock second
over a short rolling window kept by the mod, so it is `null` until two samples exist.

Takes no parameters.

Returns `ups`, `game_speed`, `tick_paused` and `tick`.

### `memory_metrics`

**operation**: **memory_metrics**

**scope**: **read**

Reads connected players, surface chunk counts and research queues. Host RSS is
read Python-side from `resource.getrusage` and added as `host_rss_bytes`, because
the Lua sandbox cannot see it.

Takes no parameters.

Returns `connected_players`, `surfaces` (each with `name` and `loaded_chunks`),
`forces` (each with `name` and `research_queue_length`) and `host_rss_bytes`.

### `entity_metrics`

**operation**: **entity_metrics**

**scope**: **read**

Reads a per-surface entity census: total, top types and top forces. The top
five types and forces are ranked from a sample of up to 500 entities, then
re-counted exactly.

Takes no parameters.

Returns `surfaces`, each with `name`, `total`, `top_types` and `top_forces`
(each a list of `name` and `count`).

### `health`

**operation**: **health**

**scope**: **read**

Runs the mod.s built-in checks: JSON round-trip, operation registry, and the
metrics and control operations. Read-only: it only calls operations and reports.
A player can run the same suite in chat with `/automatron health` (short verdict) or
`/automatron health json` (full report).

Takes no parameters.

Returns `passed`, `failed`, `total`, `factorio_version` and `checks` (each with
`name`, `passed` and `detail`).

### `execute_command`

**operation**: **execute_command**

**scope**: **admin**

Runs a console command through the mod's command table. Admin scope: any console
command disables achievements. Fails with `admin scope is disabled` when the
admin scope is off.

| Parameter   | Type   | Default  | Description             |
| ----------- | ------ | -------- | ----------------------- |
| `name`      | string | required | Console command name    |
| `parameter` | string | unset    | Command argument string |

Returns `ok` and, on failure, `error`.

### `set_game_speed`

**operation**: **set_game_speed**

**scope**: **admin**

Sets the game speed, clamped to 0.01 to 1000. Admin scope: speed changes
disable achievements. Fails with `admin scope is disabled` when the admin
scope is off.

| Parameter | Type   | Default  | Description |
| --------- | ------ | -------- | ----------- |
| `speed`   | number | required | Game speed  |

Returns `speed`.

### `set_tick_paused`

**operation**: **set_tick_paused**

**scope**: **admin**

Pauses or resumes the game tick. Admin scope: pausing disables achievements.
Fails with `admin scope is disabled` when the admin scope is off.

| Parameter     | Type    | Default  | Description    |
| ------------- | ------- | -------- | -------------- |
| `tick_paused` | boolean | required | Pause the tick |

Returns `tick_paused`.

### `save_game`

**operation**: **save_game**

**scope**: **write**

Saves the game to the server save. A normal player can do this; it mutates save
state directly, not through the AI engineer.

Takes no parameters.

Returns `ok`.

## Conversation

### `register_agent`

**operation**: **register_agent**

**scope**: **agent**

Register an agent and the players allowed to use it. Merges one entry
into the mod's agent registry, leaving other agents untouched. An
empty `players` list allows every player.

| Parameter | Type            | Default  | Description                        |
| --------- | --------------- | -------- | ---------------------------------- |
| `agent`   | string          | required | The agent name                     |
| `players` | list of strings | required | Player usernames allowed to use it |

Returns `{ok: true}`.

## Lua

### `execute_lua`

**operation**: **none**

**scope**: **admin**

Runs Lua in the game with full scripting access. It does not use the
operations of the mod.

| Parameter | Type   | Default  | Description |
| --------- | ------ | -------- | ----------- |
| `code`    | string | required | Lua source  |

Returns the raw text that the command prints, without an envelope.

- The code runs through `/silent-command`. Print with
  `rcon.print(helpers.table_to_json(value))` to return data.
- The mod's `/mcp` console command and operations are reachable from Lua through
  `remote.call("automatron-mcp", ...)` (`get_agent` for the engineer, `invoke` for an
  operation).
- Factorio disables achievements for a save once a Lua command runs in it.
- The call is not retried. The tool returns whatever Factorio prints and does not
  inspect it, so a Lua error is not reported as a tool error.

```lua
local engineer = remote.call("automatron-mcp", "get_agent")
rcon.print(helpers.table_to_json({surface = engineer.surface.name, position = engineer.position}))
```

## Snapshots

### `create_snapshot`

**operation**: **snapshot_create**

**scope**: **write**

Stores a snapshot of the world: label, kind, tick, server config allowlist,
per-surface entity counts, researched technologies and production totals
(items and fluids). Snapshots live in `storage` (surviving save/load); manual
snapshots are capped at 50 and automatic ones at 200.

Takes `label` (required, 1-80 printable characters).

Returns the stored snapshot.

### `list_snapshots`

**operation**: **snapshot_list**

**scope**: **read**

Lists stored snapshots, newest first.

Takes `limit` (default 50, maximum 250).

Returns `snapshots`, each with `id`, `label`, `kind` and `tick`.

### `diff_snapshots`

**operation**: **snapshot_diff**

**scope**: **read**

Diffs a snapshot against another, or against now when `other_id` is omitted.

Takes `id` and optional `other_id`. Without `other_id` the diff is against a
live capture, which is stored as an automatic snapshot (read scope: the
capture is a side effect of the diff, not a manual snapshot).

Returns `from_id`, `to_id`, `tick_delta`, `minutes_elapsed`, per-surface
`entities_added`/`entities_removed` by name, `research_completed` and
`top_produced` (amount and `per_min`, capped at 30).

## Diagnostics

Every diagnostic returns worst-first: the worst problem, not the first
entity found. Positions carry both `x`/`y` and a `[gps=...]` string.

### `inspect_area`

**operation**: **inspect_area**

**scope**: **read**

Diagnoses an area: problem entities plus the power summary.

Takes `surface` (default `nauvis`), optional `position`, `radius`
(default 64) and `limit` (default 20).

Returns `problems` and `power`.

### `inspect_power`

**operation**: **inspect_power**

**scope**: **read**

Reports electric networks, starved networks first, then lowest
accumulator charge. Includes production/consumption in kW and the
biggest producers and consumers.

### `base_power_overview`

**operation**: **base_power_overview**

**scope**: **read**

Alias of `inspect_power`.

### `inspect_threats`

**operation**: **inspect_threats**

**scope**: **read**

Reports enemy nests, worms and demolishers, nearest first, with
distance, compass direction and `[gps]`.

### `inspect_pollution`

**operation**: **inspect_pollution**

**scope**: **read**

Reports smoke, spores, most polluted chunks and biggest polluters.

### `inspect_defenses`

**operation**: **inspect_defenses**

**scope**: **read**

Reports turrets, walls, gates, mines and radars, worst problems first.

### `base_defenses_overview`

**operation**: **base_defenses_overview**

**scope**: **read**

Alias of `inspect_defenses`.

### `logistic_networks`

**operation**: **logistic_networks**

**scope**: **read**

Reports roboport networks: robots, charging queues and biggest stocks.
Optional `item` lists that item across networks.

### `inspect_transport`

**operation**: **inspect_transport**

**scope**: **read**

Reports belts, inserters and pipes, stuck inserters first.

### `inspect_resources`

**operation**: **inspect_resources**

**scope**: **read**

Reports resource patches, largest first, with `[gps]` centres.

### `base_resources_overview`

**operation**: **base_resources_overview**

**scope**: **read**

Alias of `inspect_resources`.

### `list_trains`

**operation**: **list_trains**

**scope**: **read**

Lists trains, problem trains first: no path, destination full, no
schedule, long waits.

## Chemistry and Regions

### `fluid_ports`

**operation**: **fluid_ports**

**scope**: **read**

Read a recipe's fluid inputs and outputs and a machine's fluidbox
connections.

Takes `recipe` and `machine`.

### `compile_chemical_cell`

**operation**: **compile_chemical_cell**

**scope**: **write**

Compile a rate-sized chemical cell: machine count and byproduct
sinks for a fluid recipe.

Takes `recipe`, `machine`, `product`, `rate` (60) and optional
`sinks`.

### `test_chemical_cell`

**operation**: **test_chemical_cell**

**scope**: **read**

Test a compiled cell: recipe unlocked and every byproduct has a
sink.

Takes `cell_id` and `seconds` (60).

### `prepare_chemical_cell`

**operation**: **prepare_chemical_cell**

**scope**: **read**

Prepare a tested cell for placement. Fails if the cell fails its
test.

Takes `cell_id`, `trial_id`, `seconds` (60) and optional `offset`.

### `register_region`

**operation**: **register_region**

**scope**: **write**

Register a named region with an area and production targets.

Takes `name`, `area` and optional `targets`.

### `read_memory`

**operation**: **read_memory**

**scope**: **read**

Read the world memory key/value store. No key returns the whole
store; a key reads one entry.

### `write_memory`

**operation**: **write_memory**

**scope**: **write**

Write one entry in the world memory key/value store. Takes `key`
and `value`.

### `world_overview`

**operation**: **world_overview**

**scope**: **read**

List registered regions and the event counter. Takes no
parameters.

### `region_scan`

**operation**: **region_scan**

**scope**: **read**

Scan a registered region: entity counts and target production.

Takes `name` and optional `surface`.

### `events_since`

**operation**: **events_since**

**scope**: **read**

List recorded events with an id greater than `after` (0).

### `trace_shortage`

**operation**: **trace_shortage**

**scope**: **read**

Trace a shortage in a region: clues from the recipe's unlock
state and ingredients.

Takes `region` and `recipe`.

### `compile_production_line`

**operation**: **compile_production_line**

**scope**: **write**

Compile a production line record for a recipe. Takes `recipe`
and optional `plan_id`.

### `regional_route`

**operation**: **regional_route**

**scope**: **read**

Route between two points: distance and exit direction. Takes
`start`, `end` and optional `exit_direction` (4).

### `simulate_line`

**operation**: **simulate_line**

**scope**: **read**

Simulate a compiled production line. Takes `line_id` and
`seconds` (60).

### `prepare_validated_line`

**operation**: **prepare_validated_line**

**scope**: **read**

Prepare a validated production line for placement. Takes
`line_id`, `trial_id` and optional `offset`.

## Chat

### `announce`

**operation**: **chat_announce**

**scope**: **chat**

Broadcast a message to everyone in-game. Sanitized in the mod: 300
chars, control characters stripped, rate-limited.

Takes `text`.

Returns `ok` and the sanitized `text`.

### `say`

**operation**: **chat_say**

**scope**: **chat**

Say a message to one player (`player`), or to everyone when `player`
is omitted. Same sanitization as `announce`.

Takes `text` and optional `player`.

Returns `ok`, the sanitized `text` and the `player` name when set.
