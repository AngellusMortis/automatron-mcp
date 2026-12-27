# KillM chat plan (maybe)

Integrate KillM's in-game chat (Conversa tab + `/ia`) into Automatron MCP.
**Maybe:** only if the MCP bridge chat is wanted. It is a different product
shape: a human types in-game, an external executor answers with an LLM.

Source of truth: `~/Downloads/killm_0.1.34.zip`, extracted to
`/tmp/killm/killm_0.1.34/`: `lib/chat.lua` (428 lines), `lib/approval.lua`
(387), `lib/gui.lua` (465).

Attribution: every chat commit names claudio_sbc and the KillM version
(0.1.34) it came from; `CREDITS.md` carries the `KillM` section (Mod Portal
user `claudio_sbc`, no GitHub link exists).

## What it is

The mod is a dumb queue. A message can only enter `storage` from in-game
handlers (the Conversa tab or `/ia`) typed by an authorized player. There
is no RCON operation that creates a message. RCON operations only read
the queue, advance a message, and drop one blueprint into the author's
inventory.

Flow:

1. Player types `/ia <msg>` or the Conversa tab's textfield. `submit`
   enforces: authorized (admin, optionally the one named in
   `facllm-chat-owner`; single-player always allowed), ≤500 bytes,
   ≤2s between messages, max 5 pending, 10-minute expiry, 30-message
   history cap.
2. The external Python executor calls `chat_poll` constantly. It sets
   `last_seen`/`llm_ok` (the GUI shows "offline" after 10s without a poll)
   and returns pending messages.
3. `chat_claim` flips a message to `thinking` and returns its text, the
   last 6 answered Q&A pairs, and a snapshot: agent position/health/
   inventory/action, `attention.scan` (base status), ghosts near
   connected players.
4. The executor feeds that to the LLM. `chat_reply` sets `answered` and
   prints the reply to the player's chat. `chat_release` puts it back in
   the queue if the model was unreachable.
5. `chat_deliver_blueprint` (0.1.34) imports a blueprint string into a
   scratch inventory, validates it, and places it in the author's main
   inventory. Once per message.

Phase 1 is read-only: chat never turns a model reply into an approval
request. The approval window (`lib/approval.lua`) is a separate system
for MCP-driven operations and chat never feeds it.

## Commits (if implemented)

1. `feat(mod): chat queue and /ia command` — `lib/chat.lua` ported:
   queue, `submit`, `chat_poll`/`chat_claim`/`chat_release`/`chat_reply`,
   English UI, `automatron-mcp` naming.
2. `feat(mod): Conversa chat tab` — `lib/gui.lua` chat page ported into
   the existing camera GUI or a new frame.
3. `feat(mod): chat_deliver_blueprint` — blueprint delivery operation.
4. `feat(mcp): chat executor` — Python executor polling `chat_poll`,
   claiming messages, calling the LLM, replying.

## Open questions

- Where does the executor live? KillM needs "the matching chat executor"
  (external Python). Ours would be a second `mcp/` entry point, not the
  stdio MCP server.
- Which LLM? KillM is silent in the mod; the executor owns it.
- Does chat stay read-only, or does it eventually feed approval?
