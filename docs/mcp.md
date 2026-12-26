# MCP Server

## What It Is

The MCP server is the Python package `automatron_mcp` in `mcp/`, distributed as
`automatron-mcp`. It is a [Model Context Protocol](https://modelcontextprotocol.io)
server named `Automatron MCP` that runs over stdio. It needs Python 3.15 or later and
has one dependency, the `mcp` SDK (`>=2.2,<3`, locked at 2.3.0). The version is derived
from git tags by hatch-vcs; releases are made by tagging `vX.Y.Z`.

It does nothing without the companion mod. Every tool is a call into the mod, which
holds all game logic and all state.

## What It Does

- Declares 33 tools. Each one forwards to a single mod operation and returns the mod's
  JSON response as a string. [MCP Tools](mcp-tools.md) documents every tool.
- Talks to Factorio over RCON on a loopback address, one command at a time, with a new
  connection for each command.
- Sends a `ping` every 2 seconds. The mod cancels the engineer's running action when the
  pings stop.
- Retries a call once after a socket error and reuses the request ID, so the mod never
  runs it twice.
- Offers `execute_lua`, which bypasses the operations and runs arbitrary Lua through
  `/silent-command`.

It defines no prompts and no resources. [Architecture](architecture.md) describes the
protocol between the server and the mod.

## Configuration

The server reads four environment variables and takes no command-line arguments.

| Variable                      | Default     | Purpose                                                                                                                                                                                            |
| ----------------------------- | ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `FACTORIO_RCON_PASSWORD`      | none        | RCON password                                                                                                                                                                                      |
| `FACTORIO_RCON_PASSWORD_FILE` | none        | Path of a file that holds the password. Used when `FACTORIO_RCON_PASSWORD` is unset or empty. The file is read as UTF-8, with or without a byte order mark, and surrounding whitespace is removed. |
| `FACTORIO_RCON_HOST`          | `127.0.0.1` | RCON host. Must be `127.0.0.1`, `localhost` or `::1`.                                                                                                                                              |
| `FACTORIO_RCON_PORT`          | `27075`     | RCON port, an integer from 1 to 65535                                                                                                                                                              |

## Running

An MCP client starts the server as a child process. Either command works from any
directory:

```sh
uv run --project /absolute/path/to/automatron-mcp/mcp automatron-mcp
```

```sh
/absolute/path/to/automatron-mcp/mcp/.venv/bin/python -m automatron_mcp
```

The second form needs the environment that `uv sync --frozen` creates in `mcp/.venv`.
The console script and the `-m` form both run `automatron_mcp.__main__:main`; the tool
definitions live in `server.py` and the bridge in `bridge.py`. The full setup, with
Factorio and the mod, is in the [README](../README.md#setup).

The server starts without contacting Factorio. Calls fail until the game is reachable
and succeed once it is.

## Connection Errors

The server exits at startup with one of these:

| Message                                                   | Cause                                                                          |
| --------------------------------------------------------- | ------------------------------------------------------------------------------ |
| `ValueError: A valid RCON password and port are required` | Neither password variable yields a password, or the port is outside 1 to 65535 |
| `ValueError: Use a loopback RCON address`                 | `FACTORIO_RCON_HOST` is not one of the three loopback names                    |

A tool call fails with one of these. The MCP client sees them as
`Error executing tool <tool>: <message>`.

| Message                                                  | Cause                                                                                                                        |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `RCON unavailable; retain request_id=<id> when retrying` | Nothing accepts the connection, or it breaks or times out twice in a row                                                     |
| `RCON authentication failed`                             | Factorio rejects the password                                                                                                |
| `No matching mod response; is Automatron MCP enabled?` | The command ran, but no response carries the request ID. This is what happens when the Factorio server does not run the mod. |
| `Invalid RCON packet size`                               | The reply is not a valid RCON packet                                                                                         |
| `Unknown operation: <name>`                              | The mod does not have the operation a tool asks for, for example because it is an older version                              |

`execute_lua` reports a transport failure as `Error executing tool execute_lua` with no
further message.

## Source Guide

### Layout

| Path                                   | Contents                                                                                                                        |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `mcp/pyproject.toml`                   | Package metadata, the `mcp` dependency, the `automatron-mcp` console script, the `dev` dependency group and the ruff settings |
| `mcp/uv.lock`                          | Locked dependency versions                                                                                                      |
| `mcp/README.md`                        | Stub pointing at this guide                                                                                                     |
| `mcp/src/automatron_mcp/__init__.py` | Package docstring only                                                                                                          |
| `mcp/src/automatron_mcp/__main__.py` | CLI entry point: bridge from the environment, heartbeat, run the server                                                        |
| `mcp/src/automatron_mcp/bridge.py`   | RCON transport and the request protocol of the mod                                                                              |
| `mcp/src/automatron_mcp/server.py`   | Every tool definition                                                                                                           |

### `bridge.py`

| Name                                             | Role                                                                                                                                             |
| ------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `BridgeError`                                    | Raised for a transport error and for an operation the mod rejects                                                                                |
| `Bridge.__init__`                                | Checks the host, password and port and creates the lock. It does not connect.                                                                    |
| `Bridge._read`, `Bridge._packet`, `Bridge._send` | Read and write RCON packets                                                                                                                      |
| `Bridge.command`                                 | Runs one console command over a new connection and returns its text output                                                                       |
| `Bridge.call`                                    | Sends one request to the mod and returns the whole response envelope. Raises `BridgeError` when `ok` is `false`. Retries once on a socket error. |
| `Bridge.lua`                                     | Runs Lua through `/silent-command` and returns the text output                                                                                   |

### `server.py`

| Name               | Role                                                                                                                                                                                                                         |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `create_server`    | Builds the `MCPServer` and defines every tool as a nested `async` function decorated with `@server.tool()`. The function name is the tool name, the docstring is the tool description and the signature is the input schema. |
| `invoke`           | Helper inside `create_server`. Runs `Bridge.call` in a worker thread, turns `BridgeError` and `OSError` into a tool error and returns the envelope as JSON text.                                                             |
| `locals_to_params` | Turns the `locals()` of a tool function into the `params` object. It drops the closure names `invoke` and `server`.                                                                                                          |
| `main`             | Reads the environment, creates the `Bridge`, starts the heartbeat thread and runs the server on stdio                                                                                                                        |

Most tools are one line:
`return await invoke("<operation>", locals_to_params(locals()))`. The tools with a
single argument build `params` by hand: `get_action_status`, `import_blueprint`,
`export_blueprint` and `inspect_plan`. `execute_lua` calls `Bridge.lua` instead of
`invoke`.

## Adding a Tool

A tool needs an operation in the mod first. See
[Adding an Operation](mod.md#adding-an-operation). Then add a function inside
`create_server`. This example is a tool for `entity_inventory`, an operation that has
none:

```python
    @server.tool()
    async def entity_inventory(
        unit_number: int | None = None,
        name: str | None = None,
        position: dict[str, float] | None = None,
        surface: str | None = None,
        inventory: str | int | None = None,
    ) -> str:
        """Read one inventory of a nearby entity."""
        return await invoke("entity_inventory", locals_to_params(locals()))
```

- Parameter names go to the mod unchanged, so they must be the names the Lua handler
  reads from `p`.
- `locals_to_params` forwards every local variable. Call it before the function defines
  any other local.
- A default in the signature is always sent and replaces the mod's own default. Use
  `None` to let the mod decide.

## Development

The root `justfile` drives the mcp package from the repository root:

```sh
just install      # uv sync --project mcp --all-groups into mcp/.venv
just lint         # ruff (check --fix + format) and ty (mutates files)
just lint --check # ruff + ty, report only (used by CI)
just lint ruff    # ruff only
just lint ty      # ty only
just build        # uv build --project mcp into mcp/dist/, then the container image
just lock         # uv lock --project mcp
```

- Development tools are Ruff and ty, configured in `mcp/pyproject.toml`: line length 88,
  Python 3.15 as the target, Ruff `ALL` rules with NumPy docstrings, and ty with every
  rule an error. Run `just lint --check` from the repository root.
- CI runs the build and lint jobs in `.github/workflows/python.yml`, and
  `.github/workflows/container.yml` builds and pushes
  `ghcr.io/angellusmortis/automatron-mcp` on `vX.Y.Z` tags. The image runs only the MCP
  server (`mcp/Dockerfile`).
- The repository has no tests.
