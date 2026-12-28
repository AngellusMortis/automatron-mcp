# KillM conversation plan

Integrate KillM's in-game conversation (Conversa tab + `/ia`) into Automatron MCP.
**Maybe:** only if the MCP bridge conversation is wanted. It is a different product
shape: a human types in-game, an external executor answers with an LLM.

Source of truth: `~/Downloads/killm_0.1.34.zip`, extracted to
`/tmp/killm/killm_0.1.34/`: `lib/chat.lua` (428 lines), `lib/approval.lua`
(387), `lib/gui.lua` (465).

Attribution: every conversation commit names claudio_sbc and the KillM version
(0.1.34) it came from; `CREDITS.md` carries the `KillM` section (Mod Portal
user `claudio_sbc`, no GitHub link exists).

## What it is

The mod is a dumb queue. A message can only enter `storage` from in-game
handlers (the Conversa tab or `/ask`) typed by a player. There is no RCON
operation that creates a message. RCON operations only read the queue,
advance a message, and drop one blueprint into the author's inventory.

Flow:

1. Player types `/ask <agent> <msg>` or the Conversa tab's textfield.
   `submit` enforces: ≤500 bytes, ≤2s between messages, max 5 pending,
   10-minute expiry, 30-message history cap.
2. The external Python executor calls `conversation_poll` constantly. It
   sets `last_seen`/`llm_ok` (the GUI shows "offline" after 10s without a
   poll) and returns pending messages.
3. `conversation_claim` flips a message to `thinking` and returns its text,
   the last 6 answered Q&A pairs, and a snapshot: engineer
   position/health/inventory/action, `attention.scan` (base status),
   ghosts near connected players.
4. The executor feeds that to the LLM. `conversation_reply` sets `answered`
   and prints the reply to the player's chat. `conversation_release` puts
   it back in the queue if the model was unreachable.
5. `conversation_deliver_blueprint` (0.1.34) imports a blueprint string
   into a scratch inventory, validates it, and places it in the author's
   main inventory. Once per message.

Phase 1 is read-only: conversation never turns a model reply into an
approval request. The approval window (`lib/approval.lua`) is a separate
system for MCP-driven operations and conversation never feeds it.

## Updates (2026-12-28)

- **Scope is `agent`, not `read`/`write`.** Conversation tools are a new
  scope (`mcp/src/automatron_mcp/tools/agent/`,
  `mod/src/tools/agent/conversation.lua`): a chat agent polls and answers
  in-game messages, which neither reads nor mutates the world through the
  engineer. They still go through the same `invoke` bridge.
- **Avoid the word `chat` in implementation names.** It is a different
  in-game feature (Factorio's chat). The workflow is an AI agentic
  conversation inside the game. Names: `lib/conversation.lua`,
  `tools/agent/conversation.lua`, operations `conversation_*`, command
  `/ask`, Python module `tools/agent/conversation.py`, types
  `Conversation*`. The only `chat` left is the word in the plan title,
  `CREDITS.md` (KillM's own name) and `docs/mod/api.md` prose about
  printing replies.
- **Multiple players and multiple agents.**
  - Every message records an originating `player` (username) and the
    `agent` it is destined for.
  - MCP config `MCP_AGENTS` (JSON, `{"<agent>": ["<player>", ...]}`):
    who is allowed to use each agent. Empty list / absent agent = all
    players may use it. `MCP_AGENT` / `MCP_AGENT_PLAYERS` single-agent
    shorthand also accepted.
  - When an agent/executor is set up it declares its name and its
    allowed players (in `MCP_AGENTS`).
  - MCP handles routing: `conversation_poll` takes `agent` and returns
    only that agent's pending messages; `conversation_claim`/`release`/
    `reply`/`deliver_blueprint` act on one message id, which already
    carries its agent.
  - In-game UI only shows agents the player has access to (the Conversa
    tab lists agents from the registry pushed by `conversation_poll`;
    `/ask` accepts any agent name and the queue keeps it).
- **No standalone executor/container.** The executor is an MCP prompt
  (`docs/mcp/conversation.md`) an existing agent (e.g. Zed) follows:
  poll → claim → answer (using the other tools) → reply. No second
  entry point, no LLM config in this repo.

## Commits (if implemented)

1. `feat(mod): conversation queue and /ask command` — `lib/conversation.lua`:
   queue, `submit`, `conversation_poll`/`conversation_claim`/
   `conversation_release`/`conversation_reply`, English UI,
   `automatron-mcp` naming.
2. `feat(mod): Conversa tab` — `lib/gui.lua` conversation page ported into
   the existing camera GUI or a new frame; lists only agents the player
   has access to.
3. `feat(mod): conversation_deliver_blueprint` — blueprint delivery
   operation.
4. `feat(mcp): conversation agent tools and prompt` — `tools/agent/conversation.py`
   (poll/claim/release/reply/deliver), `MCP_AGENTS` config, Pydantic
   types, `docs/mcp/conversation.md` prompt for an existing agent.

## Open questions

- Which LLM? KillM is silent in the mod; the executor owns it. The MCP
  prompt assumes an existing agent already has one.
- Does conversation stay read-only, or does it eventually feed approval?
