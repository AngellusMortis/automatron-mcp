# Automatron MCP

Automatron MCP lets an MCP client play Factorio through an independent engineer character that follows the normal rules of the game. It is two parts that only work together:

- `mod/src/` is a Factorio 2.1 mod (`automatron_mcp` 0.1.6). It adds the engineer, runs its actions inside the game and answers JSON requests that arrive over RCON.
- `mcp/` is a Python MCP server (`automatron-mcp`). It exposes 33 tools over stdio and forwards each call to the mod.


## How It Works

```text
MCP client <--stdio--> MCP server (mcp/) <--RCON on loopback--> Factorio with the mod (mod/src/)
```

A tool call becomes one `/automatron-mcp <json>` console command. The mod runs the named operation and prints a JSON response, which the tool returns. Walking, mining, crafting and shooting are actions that the mod advances on every game tick, so they take real game time and respect reach, inventory and recipes. Everything the mod knows is stored in the save.

## Requirements

- Factorio 2.1 (`base >= 2.1.0`), running as a multiplayer server on the same machine as the MCP server.
- Python 3.12 or later and [uv](https://docs.astral.sh/uv/).

## Setup

### 1. Install the Mod

Copy the mod folder into the `mods` directory of the Factorio server and of every game client that joins it. Server and clients need the same mod version.

```sh
cp -r mod/src ~/.factorio/mods/automatron_mcp_0.1.6
```

Factorio accepts the folder name `automatron_mcp` or `automatron_mcp_0.1.6`. The `mods` directory is in the Factorio user data directory:

| System  | User Data Directory                      |
| ------- | ---------------------------------------- |
| Linux   | `~/.factorio`                            |
| macOS   | `~/Library/Application Support/factorio` |
| Windows | `%appdata%\Factorio`                     |

### 2. Start Factorio with RCON

Create an RCON password. Git ignores `.runtime/`.

```sh
mkdir -p .runtime
openssl rand -hex 16 > .runtime/rcon-password.txt
chmod 600 .runtime/rcon-password.txt
```

Start a dedicated server with RCON bound to loopback. Port 27075 is the default of the MCP server.

```sh
factorio --start-server /path/to/save.zip --rcon-bind 127.0.0.1:27075 --rcon-password "$(cat .runtime/rcon-password.txt)"
```

- The engineer only acts while the game is ticking. To keep the game running with no players connected, pass `--server-settings` with a file that sets `"auto_pause": false`.
- To run the server next to a game client on the same machine, give the server its own write directory: pass `--config` with a `config.ini` whose `[path]` section sets `write-data`, and `--mod-directory` with the mods it loads.

### 3. Join the Game

Joining is optional. It lets a person watch the engineer, and camera shots need it. In a game client choose _Multiplayer_, then _Connect to address_, and enter the address of the server (`127.0.0.1:34197` unless the server sets `--port`).

### 4. Run the MCP Server

The server speaks MCP over stdio, so the MCP client starts it. Register it with the client:

```json
{
    "mcpServers": {
        "automatron-mcp": {
            "command": "uv",
            "args": ["run", "--project", "/absolute/path/to/automatron-mcp/mcp", "automatron-mcp"],
            "env": {
                "FACTORIO_RCON_PASSWORD_FILE": "/absolute/path/to/automatron-mcp/.runtime/rcon-password.txt"
            }
        }
    }
}
```

On its first run uv creates `mcp/.venv` from `mcp/uv.lock`. To start the server by hand:

```sh
FACTORIO_RCON_PASSWORD_FILE=../.runtime/rcon-password.txt just server
```

| Variable                      | Default     | Purpose                                                          |
| ----------------------------- | ----------- | ---------------------------------------------------------------- |
| `FACTORIO_RCON_PASSWORD`      | none        | RCON password. Wins over the password file.                      |
| `FACTORIO_RCON_PASSWORD_FILE` | none        | File that holds the RCON password                                |
| `FACTORIO_RCON_HOST`          | `127.0.0.1` | RCON host. Only `127.0.0.1`, `localhost` and `::1` are accepted. |
| `FACTORIO_RCON_PORT`          | `27075`     | RCON port                                                        |

### 5. Check the Connection

Call the `automatron_ping` tool. It returns the mod version, the Factorio version, the number of connected players and the operations the mod supports. [Connection Errors](docs/mcp.md#connection-errors) explains the failures.

In the game the engineer stands near the spawn point of the `player` force on Nauvis and carries the name tag `Automatron engineer`. Any player can type this command in the chat console to open a camera panel that follows it:

```text
/automatron-mcp camera
```

## Documentation

| Document                                     | Contents                                                                                 |
| -------------------------------------------- | ---------------------------------------------------------------------------------------- |
| [docs/architecture.md](docs/architecture.md) | How the two parts talk: request lifecycle, wire protocol and heartbeat |
| [docs/mcp.md](docs/mcp.md)                   | The MCP server: what it does, configuration, errors and a guide to its source            |
| [docs/mcp-tools.md](docs/mcp-tools.md)       | Reference for all 33 MCP tools                                                           |
| [docs/mod.md](docs/mod.md)                   | The mod: what it does, a guide to its source, events and saved state                     |
| [docs/mod-api.md](docs/mod-api.md)           | The mod in the game: console commands, camera panel, remote interface and operations     |
| [HISTORY.md](HISTORY.md)                     | Changelog                                                                                |
| [CREDITS.md](CREDITS.md)                     | The upstream projects and their authors                                                  |
| [LICENSE.md](LICENSE.md)                     | MIT license                                                                              |

## Repository Layout

```text
justfile                        recipes for the mcp package: install, lint, build, lock
.github/workflows/ci.yml        CI: build the mcp package and lint Python
mcp/                            Python MCP server (installable package)
    pyproject.toml              package metadata, dependencies and ruff settings
    uv.lock                     locked dependencies
    README.md                   stub pointing at docs/mcp.md
    src/automatron_mcp/
        __main__.py             CLI entry point (automatron-mcp / python -m automatron_mcp)
        bridge.py               RCON transport and the request protocol
        server.py               tool definitions
mod/                            Factorio mod
    README.md                   stub pointing at docs/mod.md
    src/                        mod source (installed as a Factorio mod)
        info.json                   mod name, version and dependencies
        changelog.txt               changelog shown in the game
        control.lua                 command dispatcher, event wiring and remote interface
        lib/
            agent.lua               the engineer, its actions and its reach-limited operations
            world.lua               world queries and entity records
            blueprints.lua          blueprints, site search and construction plans
            camera.lua              camera panel and screenshots
docs/                           documentation
```

## License

MIT. [LICENSE.md](LICENSE.md) has the text and [CREDITS.md](CREDITS.md) names the projects this one is built from.
