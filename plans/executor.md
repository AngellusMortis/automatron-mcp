# LLM executor

A proper `automatron executor` command that answers in-game
conversation messages with an LLM, instead of the fixed reply the
current one sends. Same container, same CLI, same package — the
executor just runs as its own process next to the MCP server, over
the same Streamable HTTP session the dumb executor already uses.

## Rules

- One commit per step below, `feat(...)` prefix, named permission
  before any commit.
- Every new operation touches every layer: `mod/src/lib/*.lua`,
  `mod/src/control.lua`, `mcp/src/automatron_mcp/tools/<group>/<module>.py`,
  `mod/test/test_*.lua` (+ `mod/test/main.lua`),
  `mcp/tests/tools/<group>/test_<module>.py`,
  `mcp/tests/integration/test_ping.py` `TOOL_COUNT`, tool counts and
  docs (`README.md`, `docs/mcp/index.md`, `docs/mcp/tools.md`,
  `docs/mod/api.md`).
- Validate with `just lint --check`, `just test mcp`, `just test mod`,
  `just test e2e --ci`, `just lint docs`.
- No upstream reference: this is original, not ported.

## Current state (do not rewrite from scratch)

- `mcp/src/automatron_mcp/cli/executor.py` — `main()` / `run()`:
  one persistent `Session` (initialize + `Mcp-Session-Id`, reused
  for every request, re-initialize only on a dropped session),
  polls `conversation_poll`, claims, holds `wait` seconds while
  keeping polling (the mod marks the agent offline after 10s
  without a poll), then `conversation_reply` with a fixed
  `--reply` text. Registered as `app.command(executor_main,
name="executor")` in `cli/__init__.py`.
- The `conversation_executor` prompt (`prompts/agent/conversation.py`)
  is the instruction text for an LLM agent: register, poll, claim
  in the foreground loop, answer in a subagent, reply.
- The container `CMD` is `automatron mcp` (`mcp/Dockerfile`,
  `prod` and `dev` stages). There is no second command today.

## 1. `--dumb` flag (keep the current behaviour)

- `automatron executor --dumb` runs exactly what `executor.py`
  does today: poll, claim, hold, reply with the fixed `--reply`.
- Default (no flag) is the LLM executor from step 2.
- Tests: `--dumb` still sends the fixed reply and holds while
  polling; `--dumb` never touches the LLM backend.

## 2. LLM executor

- New package `mcp/src/automatron_mcp/executor/` (not in `cli/`,
  which is entry points only):
    - `loop.py` — the poll/claim/hold/reply loop, over the
      `Client` from `executor/client.py`.
    - `client.py` — the native MCP client: a single FastMCP
      `Client` over the Streamable HTTP transport, opened once
      for the whole run (like the current `Session`'s
      initialize + `Mcp-Session-Id`, but through the SDK, not
      hand-rolled JSON-RPC). Reconnect only on a dropped
      session. The dumb executor keeps the hand-rolled
      `Session` in `cli/executor.py`; the LLM executor never
      touches HTTP itself — only the SDK client, the backends,
      and the sandbox's parent.
    - `answer.py` — turns a claimed message into a reply: fetch
      `tools/list` and `prompts/get` for `conversation_executor`
      through the client at startup (refresh on
      `notifications/tools_changed` / `prompts_changed`, never
      on every claim), convert the MCP tool schemas to each
      backend's tool format, prompt the backend with the
      prompt's text, the claim's text, context (engineer
      position, health, inventory, current action), the last 6
      answered Q&A pairs, and the tool list; let the backend
      call tools through the client; return the final text.
      Tool calls the backend makes are dispatched by name
      through the client, one round trip each, with a
      max-iterations cap so a looping backend cannot hang the
      claim.
    - `backend.py` — one interface: `complete(messages, tools)`
      returning text or a tool call. Backends implement it, the
      loop does not know which one it is.
- The answer loop keeps polling while the backend works (same
  10s offline rule as `--dumb`), and only replies once the
  backend's final text is ready. One message at a time: never
  claim a second while one is `thinking`.
- The tool list is what the agent sees, and it is gated by
  the mod's scope settings (`scopes.set_tools`): `read` is
  always on when connected; `agent` needs `chat`; `player`,
  `write`, `chat`, `admin` only appear when enabled in-game.
  Enable them in the game before running the executor — a
  missing tool means the agent cannot use it, whatever the
  prompt says.
- `--agent`, `--url`, `--interval`, `--wait` keep their meaning.
  Add `--backend`, `--model`, `--key` (see step 3).
- The LLM executor registers the agent itself
  (`register_agent` with `--agent` and `--players`) before the
  first poll, instead of asking a human.
- `run_script` (see `plans/sandbox.md`) joins the tool list
  `answer.py` hands the backend, next to the converted
  `tools/list` entries, so the agent can loop over tools in
  Python instead of one tool call per LLM turn. It is a
  backend tool, not an MCP tool: the server never runs agent
  code.

## 3. BYOK backends

Popular formats, all bring-your-own-key (env first, `--key`
flag overrides):

- OpenAI-compatible: `OPENAI_API_KEY`, `--model` (e.g. `gpt-5`,
  or any model a compatible server serves), Chat Completions
  tool calls. The backend is OpenAI-compatible, not OpenAI-only:
  `--base-url` (env `OPENAI_BASE_URL`) points it at any server
  speaking the Chat Completions API — OpenAI itself, Ollama's
  `/v1`, LM Studio, vLLM, llama.cpp, or any other compatible
  endpoint. The model name is whatever that server serves.
- Anthropic: `ANTHROPIC_API_KEY`, Messages API tool use.
- Gemini: `GEMINI_API_KEY`, `google-genai` function calling.
- Ollama: `OLLAMA_HOST` (default `http://localhost:11434`),
  no key. Use it through the OpenAI-compatible backend with
  `--base-url http://localhost:11434/v1`, or the native
  `/api/chat` backend if that is faster.
- Copilot: GitHub Copilot token (`COPILOT_TOKEN` or the
  `copilot` CLI's token), models via the Copilot API.
- One HTTP client per backend, no shared abstraction beyond
  `backend.py`. Prefer the official SDK where one exists
  (OpenAI — which doubles as the OpenAI-compatible client —
  Anthropic, Gemini); `httpx` for Ollama and Copilot.
  `uv.lock` gains the SDKs; `mcp/pyproject.toml` keeps them
  runtime deps, not dev.
- Each backend's `--model` default is documented in
  `docs/mcp/executor.md`; never hardcode a model the user
  cannot override.
- Keys are read from env or `--key` only. Never printed in
  logs, never in the container image, never in `compose.yml`
  defaults.

## 4. Container: a second command

- `mcp/Dockerfile` keeps `CMD [".../automatron", "mcp"]`. The
  executor is a different command on the same image:
  `docker run ... ghcr.io/angellusmortis/automatron-mcp:local
executor --backend openai --model gpt-5`.
- `compose.yml` gains an `executor` service (profile `executor`,
  like `test`/`server`), same image, `command: ["executor",
"--backend", "${EXECUTOR_BACKEND:-openai}", ...]`, env from
  `.env` (`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`,
  `OLLAMA_HOST`, `COPILOT_TOKEN`), and `depends_on: mcp`.
- `just` recipes: `just executor` (LLM, `--dumb` not passed),
  `just executor-dumb`. Both run the container command, not the
  host binary, so the path is the same as production.

## 5. Docs

- `docs/mcp/executor.md`: the loop, each backend, its env var
  and model default, and how to run it (container command,
  `just executor`, `--dumb`).
- `docs/mcp/index.md` and `docs/manual-testing.md`: the LLM
  executor needs a human at a client (claim → answer → reply
  end to end); add a test plan.
- `README.md`: one bullet under What It Does.

## 6. Ghost supply fetching (KillM 0.1.38, after approval)

When ghosts need items, the executor asks in chat and waits for
approval; only then does it take items from nearby and
logistic-network chests, handcraft the rest, and build the
ghosts. Nothing leaves a chest and nothing is produced before
approval. Missing items are reported back in chat.

Prerequisites (separate, not part of this plan): the approval
window (`~/private/automatron-mcp/approval.md`) and an initiative
process. The approval window _restricts and gates_ what the AI
may do autonomously; this step only asks through it.

- `mcp/src/automatron_mcp/executor/answer.py`: a `fetch_ghosts`
  backend tool that plans the fetch, calls `request_approval`,
  and only on approval dispatches the existing `player` tools
  (`take_items`, `craft`, `deploy_ghosts`).
- Tests: no chest is emptied and no item is crafted before the
  approval is consumed; a rejected request builds nothing.

## 7. Chat-asked Follow, Stay and base autonomy (KillM 0.1.40)

Follow, Stay and base autonomy are asked in chat through the
approval window, exactly like step 6: the panel button confirms
the request was sent, the controller states its intent, and
nothing changes until approval.

Prerequisites: step 6 and the approval window.

- `mcp/src/automatron_mcp/executor/answer.py`: `follow`, `stay`
  and `set_autonomy` backend tools, each gated by
  `request_approval`.
- Tests: a chat request with no approval leaves mode unchanged.

## Order

1 → 2 → 3 → 4 → 5 → 6 → 7. Step 2 lands with one backend
(OpenAI); steps 3–4 add the rest. Do not split step 1 from
step 2: `--dumb` is only meaningful once there is an LLM
default. Steps 6–7 wait on the approval window landing first.
