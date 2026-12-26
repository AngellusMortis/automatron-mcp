# Architecture

Automatron MCP is two programs that only work together. The MCP server holds no game
logic and no state: it turns tool calls into requests for the mod. The mod does the work
inside the game and keeps all state in the save.

## Components

```text
+------------+  MCP over stdio  +--------------+  RCON over loopback TCP  +--------------------+
| MCP client | <--------------> |  MCP server  | <----------------------> |  Factorio server   |
| (an agent) |                  |     mcp/     |     /automatron-mcp <json>      | mod/src/  |
+------------+                  +--------------+                          +--------------------+
```

| Part       | Location            | Runs In                                           | Role                                                                     |
| ---------- | ------------------- | ------------------------------------------------- | ------------------------------------------------------------------------ |
| MCP server | `mcp/`              | Its own Python process, started by the MCP client | Declares the tools, forwards each call, keeps the heartbeat              |
| Mod        | `mod/src/` | The Factorio server                               | Owns the engineer, runs operations and actions, stores state in the save |

## Request Lifecycle

1. The MCP client calls a tool, for example `move_to` with `x` and `y`.
2. The tool function in `server.py` names the mod operation (`move_to`) and collects its
   arguments as `params`.
3. `Bridge.call` in `bridge.py` wraps them in a request with a new UUID and sends
   `/automatron-mcp <json>` as one RCON command.
4. Factorio runs the command handler that the mod registers (`dispatch` in
   `control.lua`). It looks the operation up and calls it with the mod state and
   `params`.
5. The handler prints one line of JSON through `rcon.print`: the request ID, `ok`, the
   game tick and either a result or an error.
6. `Bridge.call` returns the response whose ID matches. The tool returns it as a JSON
   string, or raises a tool error when `ok` is false.

Operations that take game time (`move_to`, `mine_entity`, `craft`, `shoot_at`) only
start an _action_ in step 4 and return an action ID. The mod advances the action on
every game tick, and the client polls it with `get_action_status`. See
[Actions](mod-api.md#actions).

## Wire Protocol

### RCON

The bridge speaks Source RCON. A packet is a little-endian `int32` size, an `int32` ID,
an `int32` type, a UTF-8 body and two zero bytes.

- `Bridge.command` opens a new TCP connection for every command, with a 15 second
  timeout.
- It authenticates with a type 3 packet, sends the command as a type 2 packet and
  returns the body of the first packet that carries the command's ID.
- A lock lets one command run at a time, so tool calls and the heartbeat never
  interleave.
- The host must be `127.0.0.1`, `localhost` or `::1`.
- A packet that declares a size under 10 bytes or over 64 MiB is rejected.

### Request

```text
/automatron-mcp {"id":"0ed40e5f-0256-4626-8d63-041c9da15c55","operation":"observe","params":{"surface":"nauvis","area":null,"position":null,"radius":32,"names":null,"types":null,"detailed":false,"offset":0,"limit":100}}
```

| Field       | Type   | Meaning                                                                               |
| ----------- | ------ | ------------------------------------------------------------------------------------- |
| `id`        | string | Required. Identifies the request and keys the response cache. The bridge uses a UUID. |
| `operation` | string | Name of a mod operation                                                               |
| `params`    | object | Parameters of the operation. May be left out.                                         |

- The JSON is compact and ASCII-escaped.
- A tool argument that is left unset is sent as `null`. The mod reads it as a missing
  parameter and uses its own default.
- A default declared in a tool signature is always sent, as `surface` and `radius` are
  above.
- The mod registers the command as `/automatron-mcp`. The bridge uses it.

### Response

```json
{"id": "0ed40e5f-0256-4626-8d63-041c9da15c55", "ok": true, "tick": 184320, "result": {"surface": "nauvis", "entities": [], "total": 0}}
```

```json
{"id": "365e56aa-5634-4ab7-8445-2a60046306da", "ok": false, "tick": 184322, "error": "Unknown plan"}
```

| Field    | Present                       | Meaning                                                             |
| -------- | ----------------------------- | ------------------------------------------------------------------- |
| `id`     | Unless the request is invalid | The request ID                                                      |
| `ok`     | Always                        | `true` when the operation returned, `false` when it raised an error |
| `tick`   | Unless the request is invalid | Game tick at which the operation ran                                |
| `result` | When `ok` is `true`           | What the operation returned                                         |
| `error`  | When `ok` is `false`          | The error message                                                   |

A tool returns this envelope unchanged as a JSON string. When `ok` is `false` the bridge
raises the `error` text, and the MCP client receives
`Error executing tool <tool>: <error>`.

The dispatcher itself produces three errors:

| Error                                                                            | Cause                                                                                             |
| -------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `Invalid request`                                                                | The command text is not a JSON object with a string `id`. The response has only `ok` and `error`. |
| `Unknown operation: <name>`                                                      | No operation has that name                                                                        |
| `Result could not be serialized; inspect actual state before retrying: <reason>` | The operation ran, but its result cannot be encoded as JSON                                       |

### Retries and the Response Cache

- The mod keeps the encoded response of the 512 most recent request IDs in the save. A
  request whose ID is in that cache gets the stored response, and the operation does not
  run again. Failed responses are cached too.
- When a socket error or a timeout interrupts a call, `Bridge.call` sends the same
  request once more with the same ID. If the first attempt reached the game, the retry
  receives the cached response instead of running the operation twice.
- After a second failure the bridge raises
  `RCON unavailable; retain request_id=<id> when retrying`. Code that calls
  `Bridge.call` directly can pass that ID back through `request_id`. The MCP tools
  always create a new ID.
- When the output of the command contains no JSON line with the request ID, the bridge
  raises `No matching mod response; is Automatron MCP enabled?`.

## Heartbeat

The heartbeat stops the engineer when its controller goes away.

- `main` in `server.py` sends a `ping` request every 2 seconds for as long as the server
  runs.
- Every request that arrives over RCON stores the current tick in
  `storage.automatron_mcp.heartbeat`.
- While an action runs, `agent.tick` compares the game tick with that value. After more
  than 600 ticks without a request (10 seconds at normal game speed) it cancels the
  action with the detail `Controller heartbeat expired`.
- A craft action is cancelled through `cancel_action` instead: its crafting queue is
  emptied and its detail is `Cancelled by caller`.
