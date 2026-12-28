# Automatron MCP

- Documentation: <https://angellusmortis.github.io/automatron-mcp/>

Automatron MCP: watch your factory, or let AI run it.

An MCP client plays Factorio through an independent engineer character that
follows the normal rules of the game. It is two parts that only work together:

- The **mod** (`automatron-mcp`) adds the engineer, runs its actions inside the
  game and answers JSON requests that arrive over RCON.
- The **MCP server** (`automatron-mcp`) exposes 39 tools over Streamable
  HTTP and forwards each call to the mod.

This is a fork of
[Eisai's Factorio MCP](https://github.com/eisaiii/factorio-mcp), itself forked
from [Tsyklop's Factorio LLM Use](https://github.com/Tsyklop/factorio-llm-use).
There are no real functional changes yet: the MCP server has been updated to
current Python, a container image for the MCP server has been added, and a
large number of tests have been added.

## How It Works

![MCP client, MCP server (mcp/) and Factorio with the mod (mod/src/), connected by Streamable HTTP and RCON on loopback](https://raw.githubusercontent.com/AngellusMortis/automatron-mcp/master/docs/diagrams/how-it-works.png)

A tool call becomes one `/mcp <json>` console command. The mod runs
the named operation and prints a JSON response, which the tool returns. Walking,
mining, crafting and shooting are actions that the mod advances on every game
tick, so they take real game time and respect reach, inventory and recipes.
Everything the mod knows is stored in the save.

## What It Does

- Drives the engineer with real mechanics: walk, mine, craft, shoot, place,
  transfer and preflight.
- Reads the world: entities, belt lanes and fluid ports, prototypes, recipes,
  research and trains.
- Works with native blueprints: catalog, import, export, capture, find free
  sites and place plans as ghosts.
- Gives players a camera panel that follows the engineer and saves screenshots,
  with explicit consent for server-requested shots.
- Runs explicit administrative Lua through `execute_lua` for anything the
  specific tools do not cover.
