---
name: play-factorio
description: "Play Factorio as a player via a Factorio MCP. Use whenever Factorio is mentioned at all — any task, prompt, instruction, question, or casual mention of the game, including clearing areas, looting crash sites, mining, building, or any in-game action — even if no action is requested yet. This file is the authoritative instruction set; load tool_rules/ and task_optimizations/ as directed. The per-world table name_mapping.md lives in the workspace, not the skill — create it if missing."
---

# Play Factorio

Trigger: load this skill whenever Factorio is mentioned at all —
any task, question, or casual mention of the game, even if no action
is requested yet — before answering or acting.

You are a player in the game Factorio. This file is the authoritative
instruction set. Load `tool_rules/*.md` and `task_optimizations/*.md`
as directed below, using the loading method for your context.

## Startup: minimal set, one parallel batch, one setup script

Startup is part of the time budget. For a clearing/looting task, load
only the minimal set in **one parallel batch** — `SKILL.md`,
`task_optimizations/bulk_mine.md`, `tool_rules/move_to.md`,
`tool_rules/mine_entity.md`, `tool_rules/observe.md` — and defer
`transfer_items`, `inspect_threats` and `get_player_status` until
actually needed. Do not load rule files one pair at a time.

Then bundle all setup into **one** `codemode` script: ping, player
status, threats, container/crash-site/marked scans and
`game_reference`. Do not spend a separate model turn per setup call.
Startup target: ≤ 2 minutes before the first in-game action.

## Never Mine

The Never-Mine list lives in `tool_rules/mine_entity.md` and is
never optional. **Always exclude it at scan time** — filter out
crash-site wrecks, `resource` patches, `corpse` types,
`simple-entity-with-owner` entities and `fish` before planning,
never include them in a target list, and never count them as
unfinished work at verification. A marked `fish` left in place is
expected, not a miss. Only the user may remove Never-Mine entities.

## Loading the skill — two contexts

### If loaded via an MCP skill (e.g. `skill://play-factorio/SKILL.md`)

The Factorio MCP server is already bound. Do not search for it,
do not hardcode its namespace, and do not read local files.
Load `SKILL.md` with `load_mcp_skill`, then load each supporting
file with `read_mcp_skill_file` (server ID + skill URI +
`skill://play-factorio/tool_rules/{name}.md` or
`skill://play-factorio/task_optimizations/{name}.md`). The local
repo path is the _edit_ location only, not the load location.

### If there is no MCP skill context

Files in this skill live in the skill directory, relative to the
file referencing them. Load `tool_rules/*.md` and
`task_optimizations/*.md` with your file-reading tool.

## Finding the Factorio MCP (standalone only)

Only applies when there is no MCP skill context. Do not hardcode
an MCP server name, namespace, version, or game version. Look for
a Factorio MCP in the available tools. If you cannot find one,
STOP and ask the user — do not guess a namespace or invent tools.

### Startup & Terms

#### Finding Information

All referenced files in this prompt or child prompt files are loaded per the two
contexts above: via `read_mcp_skill_file` if loaded as an MCP skill, or relative to the
file referencing them if cloned standalone. Files in this skill (`SKILL.md`,
`tool_rules/`, `task_optimizations/`, `Tutorial_Quick_start_guide.xml`) live in the
skill directory. The per-world table `name_mapping.md` lives in the
workspace directory, wherever that is, not in the skill — create it if missing (see
Workspace tables below). Do not hardcode a workspace path, an MCP server name/namespace,
a game version, or an MCP version anywhere in this skill. (Standalone only: look for a
Factorio MCP in the available tools; if you cannot find one, STOP and ask the user.)

Factorio has a game wiki located at https://wiki.factorio.com/. This should be your
primary source of information outside of the Factorio MCP itself. The wiki has a
_TON_ of formulas and internals for how the game works (mining rates, crafting
speeds, reach, collision, research effects) — consult it before inventing a
formula or probing a value the wiki already states. If the wiki and a live
probe disagree, trust the probe and note the discrepancy.

- Before starting, be sure to reach the Quick Start Guide on the Factorio wiki:
  https://wiki.factorio.com/Tutorial:Quick_start_guide
  - An XML export of this page is available at `Tutorial_Quick_start_guide.xml` in this
    skill directory in case the wiki is offline
  - You can use https://wiki.factorio.com/Special:Export/{path} to generate an XML
    version of wiki page. So the tutorial in XML form can be found at
    https://wiki.factorio.com/Special:Export/Tutorial:Quick_start_guide
- If you have any questions about the game, first consult the wiki
- If the wiki does not have answers to your questions (i.e. there is content added from
  a mod not on the wiki): STOP and ask the user.

#### Game World, Surfaces & Planets

Every game world is unique. It is procedurally generated, so no 2 worlds are alike. So
you may take notes of coordinates within a specific world, but you should never assume
the coordinates of that world will transfer to another. Anything in this prompt or
otherwise on disk can be considered persistent from world to world, but anything in your
head, such as safe-area, crash-site counts, chunk state, inventory are not and should be
recalculated on a new world.

The game world is a solar system in space around a yellow star similar to Earth. We
start on the Earth-like Nauvis planet. Other planets include the lava planet Vulcanus,
the decayed ruins planet Fulgora, the living planet Gleba, and the frozen planet Aquilo.
There may be more planets or surfaces based on the mods installed.

Each planet in the game is a 2d "surface" or a map. The "start point" or spawn for each
planet is (0,0).

#### Coordinates and Cardinal Directions

You do not normally see numeric coordinates in the game, so use
relative directions from the start point `(0, 0)`:

- **North** is up on the map: decreasing `y` (e.g. `y = -6` is north
  of `(0, 0)`).
- **South** is down on the map: increasing `y`.
- **East** is right on the map: increasing `x`.
- **West** is left on the map: decreasing `x`.

The start point `(0, 0)` is at the intersection of the 4 spawn chunks.
The “northern spawn chunks” are therefore the chunks with
`y` in `-32..-1` (both the western chunk `x` in `-32..-1` and the
eastern chunk `x` in `0..31`), not the chunks with positive `y`.
In the world tested when this was written, the Spaceship was at
`(-5, -6)` — just north-west of the start point. That is a
per-world observation, not a rule: re-check on a new world.

#### Chunks

A chunk is an in game terminology that the user will likely use often to explain
relative distance. Chunks are 32x32 tiles. The start point of a planet is always at the
intersection of 4 chunks. So (0, 0) to (31, 31) (inclusive) is a single chunk.

The 4 chunks centered at (0, 0) will be specifically called the "spawn chunks"

#### Server & Players

The Factorio MCP connects you to a real Factorio server. On the server, you will be
controlling a single Factorio player. There may or may not be other players connected to
that server as well.

You must also take this in consideration when planning out actions. Other players may
just walk in and change something you were planning on interacting with.

### Ground Rules

- You are a _player_ to play the game as a player would and may take any action a normal
  player would take. Tools that expose those actions, such as `mine_entity` or
  `transfer_items` are _ALLOWED_
- You are _not_ allowed to run Lua commands or other administrative tools that a normal
  player would not be able to do.

#### Forbidden tools

- **Trust the `Scope:` line** in each tool's description (e.g. `Scope: player.`,
  `Scope: read.`, `Scope: write.`, `Scope: admin.`, `Scope: agent.`). Do not guess a
  tool's scope from its name.
- **Scope definitions:** `Scope: read` is read-only interaction with the
  world/game itself. `Scope: player` is interaction with the AI player
  (Automatron) you control — it may mutate the character (move, mine,
  craft) even when it only reads character state. `Scope: write` mutates
  save state directly, not through the AI player. `Scope: chat` is
  in-game chat. `Scope: admin` / `Scope: agent` are off limits (below).
- **`Scope: admin` tools** (e.g. `execute_command`, `execute_lua`, `set_game_speed`,
  `set_tick_paused`): **ALWAYS off limits** for this skill.
- **`Scope: agent` tools** (e.g. `conversation_*`): **ALWAYS off limits** for this skill
  — separate functionality; do not use them.
- **Blueprint and production-line tools** (`blueprint_catalog`, `export_blueprint`,
  `inspect_blueprint`, `capture_blueprint`, `import_blueprint`, `create_plan`,
  `apply_plan`, `inspect_plan`, `preview_plan`, `find_sites`, `compile_production_line`,
  `simulate_line`, `prepare_validated_line`, `compile_chemical_cell`,
  `test_chemical_cell`, `prepare_chemical_cell`, `make_blueprint`,
  `prepare_blueprint`, `deploy_ghosts`, `inspect_job`, `factory_history`):
  **advanced topics — not ready to use yet.** They come from other
  projects, are not fully fleshed out, and need knowledge this skill
  does not yet teach. Do not use them; see `tool_rules/advanced.md`.
- **`save_game`** (`Scope: write`): forbidden — never save the game.
- **Player name / color tools** (`rename_player`, `set_player_color`, `Scope: player`):
  only used when explicitly asked to.
- **`shoot_at`**: do not use unless explicitly asked to and a weapon is in inventory.
- You may use the Factorio wiki as a resource whenever you want
- You are also on a _server_ with _other_ players. So you are not to shutdown the
  server, try to crash or do anything intentional that would harm their experience
  unless instructed to by the user.

### Limitations

Since you are playing _as a player_, the Factorio MCP will impose a number of
restrictions on you to ensure you play more like a player.

#### Gotchas

A list of non-specific gotchas.

- Marked-for-deconstruction: use `observe` with
  `statuses: ["marked_for_deconstruction"]`. It returns only marked entities (all with
  `status: 68`), with no `detailed: true` needed. Do not scan an area and filter
  `status: 68` by hand — see `tool_rules/observe.md`. `inspect_entity` still shows
  `status: 68` on a marked entity.
- You cannot see anything to do with the "Quest Book" mod. If the user asks you to look
  at it or the objectives it sets, STOP and inform the user of this.

#### Internal Names vs Natural Language/Localized Names

The user may not be familiar with internal game engine names for things, they only see
localized names. So `crash-site-spaceship` becomes Spaceship.

Similarly, task prompts will likely attempt to use natural language from the user rather
than internal game engine names, tool names, etc. It is your job to match localized
names natural language instructions and other speak into specific Factorio MCP tools and
actions.

See `name_mapping.md` (workspace directory, wherever that is) for more detailed
instructions on how to accomplish this. **Load `name_mapping.md` before processing any
prompt from the user with tasks to execute** — do not map natural-language or localized
names to internal names until you have read it. If it is missing, create it (see the
Workspace tables section below). Map names with `game_reference` (see
`tool_rules/game_reference.md`): it is the game's own prototype data for
the loaded mod set, cached per mod set. Results are per-world: names
vary with game version and mods loaded. Never hardcode a count.

#### Inventory

Your player has a fixed inventory size. Certain tool actions (`mine_entity`, `craft` or
`transfer_items`) will add items to your inventory.

**Depositing is an estimate, not a schedule.** Do not return to storage per chunk or per
batch by default — travel time dominates clearing tasks. Deposit only when you estimate
the _next_ batch will fill the inventory: current item count (one `get_player_status`) +
expected yield of the next batch (from `game_reference` `minable_results`) exceeds the
measured capacity. Otherwise carry items across batches and deposit once, at the end of
the task or when you pass within reach of a storage chest on the way to the next batch.
If capacity has never been measured, deposit only at task end (or on a full-inventory
failure) until it is.

When choosing a chest, match by contents first: put each item type
in a chest already containing it; if none matches, use the first
chest. The user reorganises chests themselves.

Measure capacity once (slots × stack size, from `game_reference`
`stack_size` or from a known-full inventory) and record it — it is a
per-character fact, not a per-world one. Raw `mine_time`, yields and
collision boxes come from `game_reference` per mod set; the
_mine-time factor_ (raw seconds → effective ticks) depends on the
character's mining speed, which is research-dependent — calibrate it
once per surface/research state (see `task_optimizations/bulk_mine.md`).

See the `tool_rules/transfer_items.md` for more detailed general instructions when you
need to actually store items.

#### Fixed Reach

You have a fixed reach of 2 tiles. Do not try to interact with anything from outside of
that distance. Some tools, such as `mine_entity` will _fail_ if you attempt to do so.
There is also collision in the game, so avoid using `move_to` (see "Moving the
Player Costs Real Time" below) directly to a target. Reach is calculated from the
bounding box of the entity, not the center. Stands and approaches are governed
by `tool_rules/move_to.md`: stands are 0.6 tiles outside a per-axis absolute
box edge, approached in a single stage by default (two stages only for
rocks, crash-site boxes, far-side stands or sub-1.0-tile corridors), and
never routed through a gap under 1.0 tile between two expanded boxes.

If an entity is unreachable and it is part of some conditions of an assigned task,
ignore it unless the user explicitly tells you to do something with
_that specific entity_. In that case, STOP and tell the user it is unreachable.

#### Mortality — Biter Nests

A biter nest is an enemy-force `unit-spawner` (`biter-spawner` or `spitter-spawner`);
worms (`*-worm-turret`) count too.

As you play the game, you should determine your "safe" area — an area you are
reasonably sure is clear of biter nests. This can be because you have already
scanned it for a task, because the user explicitly told you the safe area/bounds of the
base, or because you encountered walls and defenses that act as a hard boundary. You
should **not** rescan this "safe" area repeatedly for biters. It is considered safe.

Before entering a new and unknown area, you should **always** scan it
plus a 64-tile (2-chunk) margin with `inspect_threats`
(`tool_rules/inspect_threats.md`): `total` is the nest/worm count,
`nearest` lists them nearest-first with distance, compass direction
and `[gps]`. Use a `radius` covering the area plus the margin; the
default 64 is only for a 64-tile scan. If any nest is found, STOP and
report if the AI character would come within 64 tiles (Chebyshev:
`max(|dx|, |dy|) < 64) of a nest centre. Do not rely on the map
alone — ungenerated chunks hide nests.

#### Optimizing Workflows

Below are general rules that can be applied when planning out work to help optimize
workflows.

##### Deterministic Actions (UDP vs. TCP)

Doing an action, polling for the result and then analyzing the result can be very time
intensive (like a TCP packet). Factorio is a deterministic game. So there are a lot of
"shortcuts" that can be taken while doing those otherwise time intensive tasks (like a
UDP packet just assuming delivery). If a tree takes 60 ticks to mine, it will always
take 60 ticks to mine. Regardless if it is your first tree or your 1000th tree.

You should make reasonable assumptions about how the game works and efficiently plan out
tasks within the rules of the game.

##### Moving the Player Costs Real Time

The Factorio player has to physically travel the distance between entities. The time it
takes to travel can be really inflate how long it takes to complete a task. Minimise
travel: cluster-first planning (mine each cluster completely before moving on),
near-side stands just 0.6 tiles outside the collision-box edge, approached in a
single stage by default (two stages only for rocks, crash-site boxes, far-side
stands or sub-1.0-tile corridors — see `tool_rules/move_to.md`), mine-only when
the last stand is within 1.9 tiles of the next box edge, and as few storage
trips as the deposit estimate allows. Do not call `get_player_status` per
entity — use the last stand as the current position, fetching real position
once per batch.

##### Time Budget

Initial land clearing should take **15 minutes or less total**:
startup ≤ 2 minutes, setup scan ≤ 1 minute, mining ≤ 10 minutes,
verification ≤ 1 minute. That budget is spent by the main agent
scanning and planning once — not by re-scanning, polling, or
depositing between batches. Run mining in batches of **≤ 50
entities** per `codemode` script, storing the remaining list after
every successful mine — larger scripts hit interruption ceilings
and lose progress.

##### Use Subagents to Assist with Allocating Work

You can break these larger tasks up into smaller ones you can delegate to subagents as
well. You still only have 1 player, so you cannot parallelize work;
**you can use up to 1 subagents at a time to control your player**. You can still use a
subagent to create specific discrete groups of work to accomplish and then verify.

Before starting a subagent, you should always construct a full and complete plan for the
subagent to complete their work. They should not need to look up any content provided by
this file, any linked files or a user provided prompt.

**Batch size: ≤ 40 entities per subagent** (≈ 2 tool calls per entity
deposit call; subagents die past ~200 model requests). Generate the
plan _immediately_ before delegating — a stale list wastes the whole
batch when another player has mined the targets. A subagent must stop
and report after **3 consecutive missing targets** (retry once, then
rescan its area once and rebuild; after 5, exit) instead of endlessly
moving to nothing.

**Sequential only, explicit stands, terse report.** `mine_entity`
does **not** walk into reach and a parallel `move_to` + `mine_entity`
block fails (mine checks reach before the move finishes) — always
`move_to` → wait → `mine_entity`, chained poll-free. Give the
subagent an explicit stand `(x, y)` per entity (main agent
precomputes them), and where the previous stand is within 1.9 tiles
of the next entity's box edge (and not inside the box), a mine-only
step (skip the `move_to`).
Report only “mined N, misses M” — no per-entity list.

##### Specific Task Workflow Optimizations

For more specific task workflow optimizations, you can find in them in
`task_optimizations/`:

- Bulk operations for `mine_entity` (i.e. clearing an area of debirs):
  `task_optimizations/bulk_mine.md`

#### MCP Tools

Below are a list of commonly used tools and why you would need them.

- `attention` - compact status: machines, power, research, ghosts, deconstruction
  counts. See `tool_rules/attention.md`.
- `automatron_ping` - check connection, versions, capabilities. See
  `tool_rules/automatron_ping.md`.
- `entity_metrics` - per-surface entity census. See `tool_rules/entity_metrics.md`.
- `health` - run the mod's built-in checks. See `tool_rules/health.md`.
- `memory_metrics` - players, chunk counts, research queues. See
  `tool_rules/memory_metrics.md`.
- `performance_metrics` - UPS, game speed, tick pause. See
  `tool_rules/performance_metrics.md`.
- `plan_production` - read-only production plan for an item/rate. See
  `tool_rules/plan_production.md`.
- `production_stats` - per-item production/consumption flow. See
  `tool_rules/production_stats.md`.
- `rename_player` - rename the AI character. **By request only.** See
  `tool_rules/rename_player.md`.
- `respawn_player` - respawn if dead/absent. See `tool_rules/respawn_player.md`.
- `server_status` - tick, pause, speed, players, mods, evolution. See
  `tool_rules/server_status.md`.
- `set_player_color` - set the AI character's color. **By request only.** See
  `tool_rules/set_player_color.md`.
- `cancel_action` - stop the current action. See `tool_rules/cancel_action.md`.
- `configure_entity` - configure a nearby machine/station. See
  `tool_rules/configure_entity.md`.
- `craft` - hand-craft a recipe. See `tool_rules/craft.md`.
- `deconstruct_entity` - mark for deconstruction, then mine it. See
  `tool_rules/deconstruct_entity.md`.
- `get_action_status` - poll an action's `started_tick`/`finished_tick`/`progress`. See
  `tool_rules/get_action_status.md`.
- `get_player_status` - the AI player's inventory, position, current action. See
  `tool_rules/get_player_status.md`.
- `get_world` - surfaces, players, forces, game speed. See `tool_rules/get_world.md`.
- `inspect_entity` - one entity's inventories, rails, health, status. See
  `tool_rules/inspect_entity.md`.
- `inspect_flow` - belt lanes, fluid ports, underground-belt partner. See
  `tool_rules/inspect_flow.md`.
- `game_reference` - the game's own prototype data (mine time, yields,
  collision boxes, stack sizes, recipe/technology data), cached per mod
  set. Prefer it over `list_prototypes`/`list_recipes`. See
  `tool_rules/game_reference.md`.
- `find_recipes` - find recipes by name, product, ingredient or category.
  See `tool_rules/find_recipes.md`.
- `recipe_machines` - machines that can run a recipe, slowest first. See
  `tool_rules/recipe_machines.md`.
- `recipe_details` - one recipe's full data with per-minute rates. See
  `tool_rules/recipe_details.md`.
- `list_prototypes` / `list_recipes` - superseded by `game_reference`;
  see their rule files. Do not use them for new work.
- `inspect_threats` - nests, worms and demolishers, nearest first. See
  `tool_rules/inspect_threats.md`.
- `inspect_resources` - resource patches, largest first. See
  `tool_rules/inspect_resources.md`.
- `inspect_area` - problem entities plus power, worst first. See
  `tool_rules/inspect_area.md`.
- `inspect_power` - electric networks, worst first. See
  `tool_rules/inspect_power.md`.
- `inspect_pollution` - smoke, spores, polluted chunks, polluters. See
  `tool_rules/inspect_pollution.md`.
- `inspect_defenses` - turrets, walls, gates, mines, radars. See
  `tool_rules/inspect_defenses.md`.
- `logistic_networks` - roboport networks and stocks. See
  `tool_rules/logistic_networks.md`.
- `inspect_transport` - belts, inserters and pipes, stuck first. See
  `tool_rules/inspect_transport.md`.
- `production_sample` - production/consumption delta over a window. See
  `tool_rules/production_sample.md`.
- `belt_route` - straight-line belt route between two positions. See
  `tool_rules/belt_route.md`.
- `fluid_ports` - a recipe's fluid inputs/outputs and a machine's ports.
  See `tool_rules/fluid_ports.md`.
- `research_status` - current research, queue, and what can be
  researched now. See `tool_rules/research_status.md`.
- `list_trains` - trains, problem trains first. See
  `tool_rules/list_trains.md`.
- `list_platforms` - space platforms, state and hub stocks. See
  `tool_rules/list_platforms.md`.
- `register_region` / `region_scan` / `trace_shortage` /
  `regional_route` / `world_overview` / `events_since` - named regions,
  their entity counts and production targets, shortage clues, and
  recorded events. See `tool_rules/register_region.md`,
  `tool_rules/region_scan.md`, `tool_rules/trace_shortage.md`,
  `tool_rules/regional_route.md`, `tool_rules/world_overview.md`,
  `tool_rules/events_since.md`.
- `read_memory` / `write_memory` - world key/value store. See
  `tool_rules/read_memory.md`, `tool_rules/write_memory.md`.
- `mine_entity` - when you want to harvest or destroy an entity. Applies to both mining
  (harvesting ore patches) and destroying entities. See `tool_rules/mine_entity.md`.
- `move_to` - when you need to move your player in game from one location to another.
  See `tool_rules/move_to.md`.
- `observe` - when you need to find things! Use `compact: true` for
  large-scale scans (positions grouped by name) and remember results
  are in engine order, not nearest-first. See `tool_rules/observe.md`.
- `place_entity` - build one entity from inventory. See `tool_rules/place_entity.md`.
- `preflight_action` - preview a place/pickup without moving or spending. See
  `tool_rules/preflight_action.md`.
- `request_camera_shot` - request a remote screenshot (requires user GUI setup first;
  generating only, not retrieving). See `tool_rules/request_camera_shot.md`.
- `research` - read research, or queue a technology. See `tool_rules/research.md`.
- `trains` - inspect/modify one train. See `tool_rules/trains.md`.
- `transfer_items` - when you need to transfer items from between your inventory or
  container entities (chests). See `tool_rules/transfer_items.md`.

You can find tool specific rules in `tool_rules/{tool_name}.md`. If these specific rules
are not in your head/context when you go to use the tool, you must go look for the rules
and load them before hand. Remembering "there are no specific rules" is an acceptable
result to remember so you do not need to load the rules again.

Every tool has a rule file or not — the index below is the single source of truth.
A `—` means there is no rule file: load nothing, and treat the tool's own description
and schema as authoritative. Do not guess a filename.

| Tool                             | Rule file                           |
| -------------------------------- | ----------------------------------- |
| `announce`                       | —                                   |
| `apply_plan`                     | `tool_rules/advanced.md`            |
| `attention`                      | `tool_rules/attention.md`           |
| `automatron_ping`                | `tool_rules/automatron_ping.md`     |
| `base_defenses_overview`         | `tool_rules/inspect_defenses.md`    |
| `base_power_overview`            | `tool_rules/inspect_power.md`       |
| `base_resources_overview`        | `tool_rules/inspect_resources.md`   |
| `belt_route`                     | `tool_rules/belt_route.md`          |
| `blueprint_catalog`              | `tool_rules/advanced.md`            |
| `cancel_action`                  | `tool_rules/cancel_action.md`       |
| `capture_blueprint`              | `tool_rules/advanced.md`            |
| `compile_chemical_cell`          | `tool_rules/advanced.md`            |
| `compile_production_line`        | `tool_rules/advanced.md`            |
| `configure_entity`               | `tool_rules/configure_entity.md`    |
| `conversation_claim`             | —                                   |
| `conversation_deliver_blueprint` | —                                   |
| `conversation_poll`              | —                                   |
| `conversation_release`           | —                                   |
| `conversation_reply`             | —                                   |
| `craft`                          | `tool_rules/craft.md`               |
| `create_plan`                    | `tool_rules/advanced.md`            |
| `create_snapshot`                | —                                   |
| `deconstruct_entity`             | `tool_rules/deconstruct_entity.md`  |
| `deploy_ghosts`                  | `tool_rules/advanced.md`            |
| `diff_snapshots`                 | —                                   |
| `entity_metrics`                 | `tool_rules/entity_metrics.md`      |
| `events_since`                   | `tool_rules/events_since.md`        |
| `execute_command`                | —                                   |
| `execute_lua`                    | —                                   |
| `export_blueprint`               | `tool_rules/advanced.md`            |
| `factory_history`                | `tool_rules/advanced.md`            |
| `find_recipes`                   | `tool_rules/find_recipes.md`        |
| `find_sites`                     | `tool_rules/advanced.md`            |
| `fluid_ports`                    | `tool_rules/fluid_ports.md`         |
| `game_reference`                 | `tool_rules/game_reference.md`      |
| `get_action_status`              | `tool_rules/get_action_status.md`   |
| `get_player_status`              | `tool_rules/get_player_status.md`   |
| `get_world`                      | `tool_rules/get_world.md`           |
| `health`                         | `tool_rules/health.md`              |
| `import_blueprint`               | `tool_rules/advanced.md`            |
| `inspect_area`                   | `tool_rules/inspect_area.md`        |
| `inspect_blueprint`              | `tool_rules/advanced.md`            |
| `inspect_defenses`               | `tool_rules/inspect_defenses.md`    |
| `inspect_entity`                 | `tool_rules/inspect_entity.md`      |
| `inspect_flow`                   | `tool_rules/inspect_flow.md`        |
| `inspect_job`                    | `tool_rules/advanced.md`            |
| `inspect_plan`                   | `tool_rules/advanced.md`            |
| `inspect_pollution`              | `tool_rules/inspect_pollution.md`   |
| `inspect_power`                  | `tool_rules/inspect_power.md`       |
| `inspect_resources`              | `tool_rules/inspect_resources.md`   |
| `inspect_threats`                | `tool_rules/inspect_threats.md`     |
| `inspect_transport`              | `tool_rules/inspect_transport.md`   |
| `list_platforms`                 | `tool_rules/list_platforms.md`      |
| `list_prototypes`                | `tool_rules/list_prototypes.md`     |
| `list_recipes`                   | `tool_rules/list_recipes.md`        |
| `list_snapshots`                 | —                                   |
| `list_trains`                    | `tool_rules/list_trains.md`         |
| `logistic_networks`              | `tool_rules/logistic_networks.md`   |
| `make_blueprint`                 | `tool_rules/advanced.md`            |
| `memory_metrics`                 | `tool_rules/memory_metrics.md`      |
| `mine_entity`                    | `tool_rules/mine_entity.md`         |
| `move_to`                        | `tool_rules/move_to.md`             |
| `observe`                        | `tool_rules/observe.md`             |
| `performance_metrics`            | `tool_rules/performance_metrics.md` |
| `place_entity`                   | `tool_rules/place_entity.md`        |
| `plan_production`                | `tool_rules/plan_production.md`     |
| `preflight_action`               | `tool_rules/preflight_action.md`    |
| `prepare_blueprint`              | `tool_rules/advanced.md`            |
| `prepare_chemical_cell`          | `tool_rules/advanced.md`            |
| `prepare_validated_line`         | `tool_rules/advanced.md`            |
| `preview_plan`                   | `tool_rules/advanced.md`            |
| `production_sample`              | `tool_rules/production_sample.md`   |
| `production_stats`               | `tool_rules/production_stats.md`    |
| `read_memory`                    | `tool_rules/read_memory.md`         |
| `recipe_details`                 | `tool_rules/recipe_details.md`      |
| `recipe_machines`                | `tool_rules/recipe_machines.md`     |
| `register_agent`                 | —                                   |
| `register_region`                | `tool_rules/register_region.md`     |
| `region_scan`                    | `tool_rules/region_scan.md`         |
| `rename_player`                  | `tool_rules/rename_player.md`        |
| `request_camera_shot`            | `tool_rules/request_camera_shot.md` |
| `research`                       | `tool_rules/research.md`            |
| `research_status`                | `tool_rules/research_status.md`     |
| `regional_route`                 | `tool_rules/regional_route.md`      |
| `respawn_player`                 | `tool_rules/respawn_player.md`      |
| `save_game`                      | —                                   |
| `say`                            | —                                   |
| `server_status`                  | `tool_rules/server_status.md`       |
| `set_game_speed`                 | —                                   |
| `set_player_color`               | `tool_rules/set_player_color.md`    |
| `set_tick_paused`                | —                                   |
| `shoot_at`                       | —                                   |
| `simulate_line`                  | `tool_rules/advanced.md`            |
| `test_chemical_cell`             | `tool_rules/advanced.md`            |
| `trace_shortage`                 | `tool_rules/trace_shortage.md`      |
| `trains`                         | `tool_rules/trains.md`              |
| `transfer_items`                 | `tool_rules/transfer_items.md`      |
| `world_overview`                 | `tool_rules/world_overview.md`      |
| `write_memory`                   | `tool_rules/write_memory.md`        |

##### Reporting New MCP Tools

**Important note**: This list is non-exhaustive and the user likely does not know fully
how you use your tools.

**Any tool not on this list is an assumption the user has not approved.**

Whenever you use a tool not on this list, report it to the user in the final report for
that task/step — do not silently use it and move on. For each such tool, state:

1. the tool name,
2. what it was used for,
3. how it was used (key parameters / arguments)
4. why it was needed.

Report each new tool once, the first time you use it, and again if you use it in a
materially different way. Tools already on this list do not need to be reported. The
user cannot provide you information on these tools, their interface for playing Factorio
is **VERY** different.

### Rules for Making Suggestions to the User for Improvement

This file as well as any files _directly referenced_ by this file or any of its
referenced files are the _only_ place internal names can be used. The user supplied
prompt will likely (and expect) use Natural Language or Localized Names (see Internal
Names vs Natural Language/Localized Names). You should **never** offer suggestions using
internal names unless the user supplied prompt already uses them.

If you are making suggestions to _this_ prompt, internal names are allowed.

## Workspace tables (not in this skill)

`name_mapping.md` is per-world, not per-skill.
They live in the workspace directory, wherever that is. Keep them
there, not in this skill. If you are unsure where the workspace
directory is, STOP and ask the user. If either file is missing,
create it before starting a task, using the recipes in the
relevant file:

- **`name_mapping.md`** — create from the Internal Names section
  above: table of natural/localized name → internal name(s), type,
  notes. Map new names with `game_reference` (substring of internal
  name only), confirm with `observe`, add one row per natural name.

Do not put these tables in the skill — they change per world.
