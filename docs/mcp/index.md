# MCP Server

## What It Is

The MCP server is the Python package `automatron_mcp` in `mcp/`, distributed as
`automatron-mcp`. It is a [Model Context Protocol](https://modelcontextprotocol.io)
server named `Automatron MCP` that runs over Streamable HTTP. It needs
Python 3.15 or later and has two dependencies, `fastmcp` (`>=4.2.11`) and
`pydantic` (`>=2.14.2`). The version is derived from git tags by hatch-vcs;
releases are made by tagging `vX.Y.Z`.

It does nothing without the companion mod. Every tool is a call into the mod, which
holds all game logic and all state.

## What It Does

- Declares 103 tools. Each one forwards to a single mod operation and returns the mod's
  `result` validated into a Pydantic model from `types.py`, delivered as structured
  output. [MCP Tools](tools.md) documents every tool.
- Talks to Factorio over RCON, one command at a time, reusing a single authenticated
  connection for every command (a new socket is opened only after a drop).
- Sends a `poll` every 2 seconds. The mod cancels the engineer's running action when the
  polls stop.
- Retries a call once after a socket error and reuses the request ID, so the mod never
  runs it twice.
- Hides tools and prompts for disabled scopes. The server starts with only
  the connection tools (`automatron_ping`, `server_status`, `health`), then
  probes the mod's `*_enabled` operations and adds the tools and prompts of
  the scopes it finds enabled. Scope changes enqueue a `scopes_changed`
  message in the mod's queue; the heartbeat drains it with `poll` and
  re-probes, so toggling a scope in-game takes effect on the next heartbeat
  without a restart. A dropped RCON connection removes everything except
  the connection tools.
- Offers `execute_lua`, which bypasses the operations and runs arbitrary Lua through
  `/silent-command`.

It defines four prompts: `conversation_executor`
([Conversation executor](conversation.md)) and three read-scope advice
prompts — `recommend_research`, `what_to_build_next` and
`brief_for_new_player` — which are static instruction text telling the
LLM which tools to call, with no live data. It serves skills over the
Skills extension (`io.modelcontextprotocol/skills`, SEP-2640) when
`MCP_SKILLS_DIR` points at a directory of skill folders.
[Architecture](../architecture.md) describes the protocol between the server and the
mod.

## Configuration

The server reads thirteen environment variables and takes no command-line arguments.
The password can come from either `FACTORIO_RCON_PASSWORD` or
`FACTORIO_RCON_PASSWORD_FILE`, but not both: setting both exits at startup.

| Variable                         | Default     | Purpose                                                                                                                                                                                                                                                                                                    |
| -------------------------------- | ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `FACTORIO_RCON_PASSWORD`         | none        | RCON password                                                                                                                                                                                                                                                                                              |
| `FACTORIO_RCON_PASSWORD_FILE`    | none        | Path of a file that holds the password. Mutually exclusive with `FACTORIO_RCON_PASSWORD`. The file is read as UTF-8, with or without a byte order mark, and surrounding whitespace is removed.                                                                                                             |
| `FACTORIO_RCON_HOST`             | `127.0.0.1` | RCON host.                                                                                                                                                                                                                                                                                                 |
| `FACTORIO_RCON_PORT`             | `27075`     | RCON port, an integer from 1 to 65535                                                                                                                                                                                                                                                                      |
| `MCP_HOST`                       | `0.0.0.0`   | Address the Streamable HTTP server binds to                                                                                                                                                                                                                                                                |
| `MCP_PORT`                       | `8000`      | Streamable HTTP port, an integer from 1 to 65535                                                                                                                                                                                                                                                           |
| `MCP_TRANSPORT`                  | `http`      | SDK transport: `http` (Streamable HTTP) or `stdio`                                                                                                                                                                                                                                                         |
| `MCP_AUTH_TOKEN`                 | none        | Bearer token with all scopes. At least one token is required unless `MCP_AUTH_DISABLED` is `true`.                                                                                                                                                                                                         |
| `MCP_READ_AUTH_TOKEN`            | none        | Bearer token with the `read` scope only.                                                                                                                                                                                                                                                                   |
| `MCP_AUTH_TOKENS`                | none        | JSON array of `{"name", "scopes", "token"}` entries, each token carrying its own scope set.                                                                                                                                                                                                                |
| `MCP_AUTH_DISABLED`              | `false`     | `true` disables auth: every tool is visible and no `Authorization` header is required. Logs a startup warning.                                                                                                                                                                                             |
| `MCP_USER_AUTH_TOKEN_EXPIRATION` | `8h`        | Lifetime of a user token minted from `/automatron token`. Seconds, or `<number><s\|m\|h\|d>` parts like `8h` or `1h30m`.                                                                                                                                                                                          |
| `MCP_SKILLS_DIR`                 | none        | Directory of skill folders (each with a `SKILL.md`) served over the Skills extension. Unset or missing, no skills are served. `just mcp` defaults it to `.agents/skills`; the dev container to `/workspaces/automatron-mcp/.agents/skills` and the prod container bakes `.agents/skills` at `/opt/skills`. |

## Authentication

Every request sends an `Authorization: Bearer <token>` header. A token's
scopes decide which tools it can see and call, on top of the mod-controlled
scope settings: a tool is visible only when its scope is both enabled by the
mod and in the token's scope set. Requests with no or invalid header get
401; calling a tool outside the token's scopes gets 403.

At least one token is required at startup; the server exits with a
`ValueError` otherwise. `MCP_AUTH_DISABLED=true` overrides that, with a
startup warning: **AUTH DISABLED: Do not expose the MCP over the public
Internet with no authentication.** The `stdio` transport ignores tokens
(auth off), since it is local-only.

## User tokens

A player can request a personal token with `/automatron token [scope1,scope2]`
in the game. The mod queues a `create_user_token` event; the heartbeat
mints a token with `secrets.token_urlsafe(32)`, stores it in memory (one
active token per player, `read` always granted), and pushes it back to
the mod with the internal-only `return_user_token` operation, which pops
a GUI for the requesting player with the token in a read-only text box
and its expiration. The token resolves like any other Bearer token, but
it is never persisted: a restart loses it. It expires after
`MCP_USER_AUTH_TOKEN_EXPIRATION` (default `8h`).

## Running

Start the server, then point an MCP client at `http://<host>:8000/mcp`. Either command
works from any directory:

```sh
uv run --project /absolute/path/to/automatron-mcp/mcp automatron mcp
```

```sh
/absolute/path/to/automatron-mcp/mcp/.venv/bin/python -m automatron_mcp mcp
```

The second form needs the environment that `uv sync --frozen` creates in `mcp/.venv`.
The console script and the `-m` form both run `automatron_mcp.__main__:app`; `mcp` is
one subcommand, alongside `executor` and `probe`; the HTTP
server is stateless (`stateless_http=True`), so requests can hit any instance. The tool
definitions live in `server.py` and the bridge in `bridge.py`. The full setup, with
Factorio and the mod, is in [Home](../index.md).

The server starts without contacting Factorio. Calls fail until the game is reachable
and succeed once it is.

## Credentials With Compose

`just compose up` runs the `dev` container with the source bind-mounted in and
publishes port `8000` on the host, so the server is reachable at
`http://127.0.0.1:8000/mcp`.
It reads a `.env` file at the repo root (gitignored; copy `.env.example` to
`.env`) and passes it through `env_file`, so the container sees the same
variables as the host. The password comes from `FACTORIO_RCON_PASSWORD` or
`FACTORIO_RCON_PASSWORD_FILE` (default `/factorio/config/rconpw`, the path
the Factorio server container writes), and the host and port default to
`host.docker.internal` and `27015`. Compose sets both defaults, and defines
`host.docker.internal` with `extra_hosts: host-gateway`, which resolves to
the host gateway on Linux, macOS and Windows: the built-in name only exists
on Docker Desktop, so the `extra_hosts` entry is what makes it work on all
three.

The same two password variables work when the server runs directly, for
example `FACTORIO_RCON_PASSWORD=secret just mcp` or
`FACTORIO_RCON_PASSWORD_FILE=.runtime/rcon-password.txt just mcp`.

## Connection Errors

The server exits at startup with one of these:

| Message                                                   | Cause                                                                          |
| --------------------------------------------------------- | ------------------------------------------------------------------------------ |
| `ValueError: A valid RCON password and port are required` | Neither password variable yields a password, or the port is outside 1 to 65535 |
| `ValueError: MCP_PORT must be an integer`                 | `MCP_PORT` is not an integer                                                   |
| `ValueError: MCP_TRANSPORT must be 'http' or 'stdio'`     | `MCP_TRANSPORT` is not `http` or `stdio`                                       |

A tool call fails with one of these. The MCP client sees them as
`Error executing tool <tool>: <message>`.

| Message                                                  | Cause                                                                                                                        |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `RCON unavailable; retain request_id=<id> when retrying` | Nothing accepts the connection, or it breaks or times out twice in a row                                                     |
| `RCON authentication failed`                             | Factorio rejects the password                                                                                                |
| `No matching mod response; is Automatron MCP enabled?`   | The command ran, but no response carries the request ID. This is what happens when the Factorio server does not run the mod. |
| `Invalid RCON packet size`                               | The reply is not a valid RCON packet                                                                                         |
| `Unknown operation: <name>`                              | The mod does not have the operation a tool asks for, for example because it is an older version                              |

`execute_lua` reports a transport failure as `Error executing tool execute_lua` with no
further message.

## Source Guide

### Layout

| Path                                     | Contents                                                                                                                                                       |
| ---------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `mcp/pyproject.toml`                     | Package metadata, the `cyclopts`, `fastmcp` and `pydantic` dependencies, the `automatron` console script, the `dev` dependency group and the ruff settings     |
| `mcp/uv.lock`                            | Locked dependency versions                                                                                                                                     |
| `mcp/README.md`                          | Stub pointing at this guide                                                                                                                                    |
| `mcp/src/automatron_mcp/__init__.py`     | Package docstring only                                                                                                                                         |
| `mcp/src/automatron_mcp/__main__.py`     | CLI entry point: delegate to the Cyclopts app in `cli/__init__.py`                                                                                             |
| `mcp/src/automatron_mcp/bridge.py`       | RCON transport and the request protocol of the mod                                                                                                             |
| `mcp/src/automatron_mcp/cli/__init__.py` | Cyclopts app: the `mcp` subcommand (environment parsing, heartbeat task, run the server)                                                                       |
| `mcp/src/automatron_mcp/cli/executor.py` | `executor` subcommand: poll, claim and reply as one agent over one persistent session                                                                          |
| `mcp/src/automatron_mcp/cli/probe.py`    | `probe` subcommand: `initialize`, `tools/list`, `health` and `automatron_ping` against a running server                                                        |
| `mcp/src/automatron_mcp/server.py`       | The module-level `FastMCP` server, bridge binding and the `invoke` / `invoke_lua` helpers                                                                      |
| `mcp/src/automatron_mcp/types.py`        | Pydantic models for every tool's `result`, plus the `Envelope` wrapper used to validate them                                                                   |
| `mcp/src/automatron_mcp/registry.py`     | `Scope` enum, the global `REGISTRY` and the `@register` decorator that records each tool and prompt with its scope and `always_enabled` flag                   |
| `mcp/src/automatron_mcp/scopes.py`       | `set_tools(scopes, connected)`: the single entry point that `add_tool`/`remove_tool` (and `add_prompt`/`remove_prompt`) the registry to match the mod's scopes |
| `mcp/src/automatron_mcp/tools/`          | Tool definitions grouped by what each tool needs (`read`, `player`, `admin`, `write`, `agent`)                                                                 |

### `bridge.py`

| Name                                             | Role                                                                                                                                             |
| ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `BridgeError`                                    | Raised for a transport error and for an operation the mod rejects                                                                                |
| `Bridge.__init__`                                | Checks the host, password and port and creates the lock. It does not connect.                                                                    |
| `Bridge._read`, `Bridge._packet`, `Bridge._send` | Read and write RCON packets                                                                                                                      |
| `Bridge.command`                                 | Runs one console command over the reused, authenticated connection (connecting only when the socket is absent) and returns its text output       |
| `Bridge.call`                                    | Sends one request to the mod and returns the whole response envelope. Raises `BridgeError` when `ok` is `false`. Retries once on a socket error. |
| `Bridge.lua`                                     | Runs Lua through `/silent-command` and returns the text output                                                                                   |

### `server.py` and `tools/`

| Name               | Role                                                                                                                                                                                                                                                                                                  |
| ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `server`           | The module-level `FastMCP` server. Tools and prompts are module-level functions decorated with `@register(scope=...)`; nothing is added to the server until `scopes.set_tools` runs. The function name is the tool name, the docstring is the tool description and the signature is the input schema. |
| `configure`        | Binds the `Bridge` that `invoke` and `invoke_lua` use. Called once by the CLI before `server.run_http_async()` / `run_stdio_async()`.                                                                                                                                                                 |
| `invoke`           | Awaits `Bridge.call`, turns `BridgeError` and `OSError` into a tool error, then validates the envelope into `Envelope[model]` and returns its `result` model. With no model it returns the raw envelope dict.                                                                                         |
| `locals_to_params` | Turns the `locals()` of a tool function into the `params` object. It drops framework locals such as `invoke` and `server`.                                                                                                                                                                            |

Tools are split by what each tool needs. `tools/read/` reads game information
without the AI engineer and without mutating save state (`world`, `production`,
`blueprints`, `plans`, `camera`, `metrics`, `health`). `tools/write/` modifies
save state directly,
not through the AI engineer (`blueprints`, `plans`, `production`, `trains`,
`control`).
`tools/player/` acts through the AI engineer, as a normal player would, split
into `state.py`, `actions/` (`act`, `lifecycle`) and `interaction/`
(`placement`, `transfer`, `configuration`, `mining`). `tools/admin/` holds
things a normal player cannot do or that disable achievements (`control`,
`lua`).
`tools/__init__.py` imports every group. `cli/__init__.py` imports `tools` so
the groups register before `server.run()`. The unit tests import it for the same reason.

### Scopes

Every tool and prompt belongs to a scope: `read`, `player`, `write`, `admin`
or `agent`. `read` cannot be disabled. The mod has one runtime-global setting
per other scope; the MCP server polls the matching `*_enabled` probe
operation (read-scope, so it stays visible) and calls `set_tools` with the
scopes it finds enabled. `set_tools` adds `read` to the scope set itself, so
callers cannot disable it, and only flips a tool or prompt's state when it
actually changes. The three connection tools (`automatron_ping`,
`server_status`, `health`) are `always_enabled`: they stay on the server
even while RCON is down. When RCON connects, `set_tools` adds every tool and
prompt of the enabled scopes; when it drops, it removes them again.

Most tools are one line:
`return await invoke("<operation>", locals_to_params(locals()), <Model>)`. No-parameter
tools pass the model as a keyword: `invoke("ping", model=PingResult)`. The tools with a
single argument build `params` by hand: `get_action_status`, `import_blueprint`,
`export_blueprint` and `inspect_plan`. `execute_lua` calls `invoke_lua` instead of
`invoke`, which returns a `LuaResult`.

## Adding a Tool

A tool needs an operation in the mod first. See `AGENTS.md`. Then add a function to the
matching module in `tools/`. This example is a tool for `entity_inventory`, an operation
that has none:

```python
from automatron_mcp.registry import Scope, register
from automatron_mcp.types import EntityInventoryResult


@register(scope=Scope.READ)
async def entity_inventory(
    unit_number: int | None = None,
    name: str | None = None,
    position: dict[str, float] | None = None,
    surface: str | None = None,
    inventory: str | int | None = None,
) -> EntityInventoryResult:
    """Read one inventory of a nearby entity."""
    return await invoke(
        "entity_inventory", locals_to_params(locals()), EntityInventoryResult
    )
```

- Parameter names go to the mod unchanged, so they must be the names the Lua handler
  reads from `p`.
- `locals_to_params` forwards every local variable. Call it before the function defines
  any other local.
- A default in the signature is always sent and replaces the mod's own default. Use
  `None` to let the mod decide.

## Development

Set up, recipes and CI live in [Contributing](../contributing.md). The unit tests in
`mcp/tests/` cover the tools against a fake bridge, and `mcp/tests/integration/`
reuses the Pydantic models against a live server.
