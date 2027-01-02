# Automatron MCP

- Documentation: <https://angellusmortis.github.io/automatron-mcp/>

Automatron MCP: watch your factory, or let AI run it.

An MCP client plays Factorio through an independent engineer character that
follows the normal rules of the game. It is two parts that only work together:

- The **mod** (`automatron-mcp`) adds the engineer, runs its actions inside the
  game and answers JSON requests that arrive over RCON.
- The **MCP server** (`automatron-mcp`) exposes 104 tools over Streamable
  HTTP and forwards each call to the mod.

## How It Works

![MCP client, MCP server (mcp/) and Factorio with the mod (mod/src/), connected by Streamable HTTP and RCON on loopback](https://raw.githubusercontent.com/AngellusMortis/automatron-mcp/master/docs/diagrams/how-it-works.png)

A tool call becomes one `/mcp <json>` console command. The mod runs
the named operation and prints a JSON response, which the tool returns. Walking,
mining, crafting and shooting are actions that the mod advances on every game
tick, so they take real game time and respect reach, inventory and recipes.
Everything the mod knows is stored in the save.

- Snapshots: store world state and diff it later.
- Watching: the read tools report the world as it is — entities, belt lanes
  and fluid ports, production flow, UPS, memory and entity counts, a text
  vision map of tiles around a position, and an
  Automatron panel that follows the engineer live and saves screenshots. Nothing
  mutates the save; you just see it.
- Playing: the same tools let an MCP client _play_ the game through the
  engineer — walk, mine, craft, place, transfer and build from native
  blueprints, with the engine enforcing reach, inventory and recipes on every
  tick. The AI is a player, not a script.
- Security: you decide which features an AI may use. Every tool belongs to
  a scope — `read`, `player`, `write`, `admin`, `agent` — and a runtime
  setting in the game turns each scope off, hiding its tools and prompts
  from the MCP server and making its operations no-ops. `read` is always
  on. Conversation agents are gated by player: each agent is declared in
  `MCP_AGENTS` with the players allowed to use it, and the in-game panel
  shows only the agents a player may use. A disabled scope is not just
  hidden — it cannot act.

Setup, configuration and running the MCP server are in the
[MCP Server documentation](https://angellusmortis.github.io/automatron-mcp/mcp/),
and the mod is installed from the
[Factorio Mod Portal](https://mods.factorio.com/mod/automatron-mcp).

## What It Does

- Drives the engineer with real mechanics: walk, mine, craft, shoot, place,
  transfer and preflight.
- Reads the world: entities, belt lanes and fluid ports, prototypes, recipes,
  research and trains.
- Works with native blueprints: catalog, import, export, capture, find free
  sites and place plans as ghosts.
- Reads server status, UPS and memory metrics, and runs an in-game health
  built-in checks.
- Gates tools behind static Bearer tokens: each token carries its own set of
  scopes, so a read-only client sees only read tools.
- Lets players request their own token with `/automatron token`, shown in a popup
  GUI and stored in memory only until it expires.
- Runs control operations: console commands, game speed, tick pause and saving.
- Watches for you: the `attention` tool reports only what needs action right
  now, and a Automatron panel follows the engineer, saves screenshots and shows
  the engineer's health, current action and item count, with explicit consent for
  server-requested shots. The camera and conversation toolbar buttons can be hidden
  per player; both panels stay reachable by command.
- Runs explicit administrative Lua through `execute_lua` for anything the
  specific tools do not cover.
- Turns each scope (`admin`, `player`, `write`, `agent`; `read` is always
  on) off in-game, hiding its tools and prompts from the MCP server.
- Serves the `play-factorio` skill over the Skills extension, so clients
  can discover and load it from the MCP server itself.

## Credits

See [CREDITS](https://angellusmortis.github.io/automatron-mcp/credits/) for
where the pieces of the mod come from.
