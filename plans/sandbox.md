# Sandboxed Python for the agent

Let the agent write Python loops and run them against the existing
MCP tools, instead of one tool call per LLM turn. The code is
**untrusted**: it is written by the LLM, runs unattended, and must
not reach HTTP, the filesystem outside a jail, `os`, or a shell.

The agent's only capability is the allowed tools. Everything else
is the process boundary, not Python.

## Rules

- One commit per phase, `feat(...)` prefix, named permission before
  any commit.
- No upstream reference: this is original, not ported.
- Validate with `just lint --check`, `just test mcp`, `just lint docs`
  (no Lua, no RCON, no new MCP tools — the sandbox is client-side
  in the executor, see `plans/executor.md` §2).
- The sandbox is a backend tool, not an MCP tool: `run_script`
  joins the tool list `answer.py` hands the backend, next to the
  converted `tools/list` entries. The MCP server never runs agent
  code.

## What the agent gets

One tool, `run_script(code, timeout=30)`:

- `code`: a Python script. It may use the control structures and
  primitives below, and the allowed tools as plain functions:
  `tool("move_to", {...})`, `tool("observe", {})`, and so on —
  one function, name plus arguments, returning the tool's
  `structuredContent` dict.
- A jailed directory, mounted at `/jail` inside the child, that
  the script can read and write freely. Nothing else is writable.
  The parent creates it, cleans it between runs, and caps its
  size.
- `stdout`, `stderr`, the script's return value (the value of a
  trailing expression or a top-level `result` name), and any
  exception, returned to the backend as the tool result.

No HTTP client, no `socket`, no `subprocess`, no `open` outside
`/jail`, no `import` of anything but the primitives below.

## Phase 1 — fast, honest (not trustworthy)

Good enough while the agent is supervised. A missed escape just
gets a child process with no network and no writable directory
to land in.

- `mcp/src/automatron_mcp/executor/sandbox/validate.py` — AST
  whitelist: only assignments, `if`/`elif`/`else`, `for`, `while`,
  `return`, function `def` (no decorators, no lambdas with
  closures over globals), literals, binary/unary ops, indexing,
  slicing, comprehensions, and calls to allowlisted names.
  Reject: `import`, `__import__`, `eval`, `exec`, `compile`,
  `open` outside the jail wrapper, any attribute starting with
  `_` (no `__class__`, `__globals__`, `__subclasses__`), and any
  name not in the allowlist.
- `mcp/src/automatron_mcp/executor/sandbox/run.py` — run the
  script in a child process (`multiprocessing` or a plain
  `subprocess` running a small runner module) with:
  - `__builtins__` restricted to `len`, `range`, `str`, `int`,
    `float`, `bool`, `list`, `dict`, `set`, `tuple`, `print`,
    `enumerate`, `zip`, `min`, `max`, `sum`, `abs`, `sorted`,
    `reversed`, `isinstance`, `type`, `repr`, plus the jail
    `open` wrapper and the `tool` function.
  - `RLIMIT_CPU` (from `timeout`), `RLIMIT_AS` (256 MB),
    `RLIMIT_NOFILE` (64), cwd set to the jail.
  - The jail `open` wrapper resolves the path and rejects
    anything outside the jail directory.
- `tool(name, args)` is a thin callable that calls
  `Session.call()` (the existing HTTP session in
  `cli/executor.py`). An escape via `tool.__globals__` can reach
  `urllib` — accepted for phase 1, fixed in phase 2 by making
  `tool` an IPC proxy.
- Tests: a loop over tools works; `import os` is rejected;
  `__class__` is rejected; `open("../x")` is rejected; a script
  writing to the jail succeeds; an infinite loop dies at the
  CPU limit.

## Phase 2 — the process is the boundary

- `bwrap` (bubblewrap) wraps the child: read-only root, empty
  network namespace, tmpfs `/tmp`, no mounts except the jail
  directory and one Unix domain socket. No `execve` except the
  interpreter (the script is passed as a file, not a shell).
- `tool()` becomes an IPC proxy: it serializes `{name, args}` to
  the parent over the socket; the parent (trusted code, the only
  HTTP client) calls the MCP session and returns the JSON. The
  child never sees a URL, a socket, or a token, and
  `tool.__globals__` contains only the socket wrapper.
- Keep the phase 1 AST whitelist and restricted builtins on top
  of it — defence in depth, and they make the error messages
  useful.
- Tests: `__subclasses__()` escape finds `os` but `os.system`
  cannot reach the network or a writable directory; a script
  cannot open a TCP socket; the jail survives a run but is
  capped; `tool()` still returns tool results.

## Order

Phase 1 first (it is what the executor plan §2 needs), phase 2
when the executor runs unattended. Do not split phase 1 from
the executor's `run_script` wiring: without it the agent has
no way to call the tool.
