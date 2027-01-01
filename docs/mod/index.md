# Mod

## What It Is

`mod/src/` is the Factorio mod `automatron-mcp` 0.1.6, titled _Automatron MCP_. It needs
Factorio 2.1 (`base >= 2.1.0`). It is a control-stage mod only: no prototypes. It has
four runtime-global settings, one per MCP scope (`admin`, `player`, `write`, `agent`),
all default on; see [Scope Toggles](api.md#scope-toggles). Two per-player settings hide
the Automatron and conversation toolbar buttons for that player only; the panels stay
reachable by command (`/automatron`, `/ask gui`). All player-visible text — settings,
GUI captions and tooltips, chat messages, command help, and the engineer name tag — is
localised through `locale/en/strings.cfg` (English fallback; other locales can be added
under `locale/<code>/`).

There is no Lua public interface. The only ways to reach the mod are the `/mcp`
console command and the operations it runs. Nothing in `docs/` documents Lua internals.

## What It Does

- Keeps one independent engineer in the game: a `character` entity of the `player` force
  with the name tag `Automatron`, which no player controls. A bare entity never
  charts, so the mod charts the same radius around it as a human character
  would, keeping the fog of war cleared where the engineer works.
- Answers JSON requests that arrive as a console command over RCON.
- Runs the engineer's walking, mining, crafting and shooting tick by tick with the
  engine's own mechanics.
- Reads the world: entities, belt lanes and fluid ports, prototypes, recipes, research
  and trains.
- Works with native blueprints: it catalogs the libraries, imports, exports and captures
  blueprints, finds free sites and places plans as ghosts.
- Gives players a Automatron panel that follows the engineer, saves screenshots and
  shows the engineer's health, current action and item count. A shot requested by
  the server needs the explicit consent of a player.
- Gives players a conversation panel: ask an agent a question in-game and see its
  answers, with only the agents that player may use shown.
- Stores everything in the save.
- Lets each MCP scope be turned off in-game: disabling a scope makes its
  operations no-op and hides its MCP tools and prompts.

[Mod API](api.md) documents the commands, the Automatron panel and the operations.
[Architecture](../architecture.md) documents the request protocol.

## Engineer Lifecycle

- The engineer is created when a save starts with the mod and when the mod is added to
  an existing save.
- The engineer appears at the first free spot within 32 tiles of the spawn position of
  the `player` force, on `nauvis` or on the first surface when `nauvis` does not
  exist.
- When the engineer dies, the mod fails the running action with the detail
  `Character died`, clears the reference and schedules a respawn 300 ticks later.
- When no engineer can be created, the mod tries again every 60 ticks.
- The replacement has an empty inventory. The mod does not touch the corpse, its items
  or any player.
