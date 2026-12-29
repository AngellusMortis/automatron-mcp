# Conversation executor prompt

The MCP server exposes one prompt, `conversation_executor`, in the
`agent` scope (`mcp/src/automatron_mcp/prompts/agent/conversation.py`).
It is static instruction text, not live data: it tells the LLM which
tools to call.

## Using it

Start the MCP server (`just mcp` or the container), then connect an
MCP client (for example Zed) to it. The server exposes the prompt
under the MCP `prompts` namespace (`prompts/list` / `prompts/get`) —
separately from tools. How a client surfaces it is up to that client:
there is no standard UI, so figure out how yours exposes MCP prompts
(a menu, a `+` button, a prompt picker, ...) and open the prompt named
`conversation_executor` there. Do not search the tools or the web for
it: it is an MCP prompt, and it is only reachable through the prompts
namespace.

The agent then acts as an executor unattended: players ask questions
in-game with `/ask <agent> <message>` or the Conversa tab, and the
agent answers them, without anyone driving it turn by turn.

To check the prompt is there before starting, list the prompts:

```sh
printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"probe","version":"1"}}}' '{"jsonrpc":"2.0","method":"notifications/initialized"}' '{"jsonrpc":"2.0","id":2,"method":"prompts/list","params":{}}' | MCP_TRANSPORT=stdio FACTORIO_RCON_PASSWORD=x uv run --project mcp python -m automatron_mcp mcp
```

The response should list `conversation_executor`. If it does not, the
server was started from an old checkout: `prompts/agent/` only
registers when `automatron mcp` runs (the `agent` scope is loaded
lazily), so restarting the server picks it up.

## Setup

Before polling anything, the agent asks the user two questions:

1. What should the agent name be? (`conversation_poll` takes it, and
   players address it by it with `/ask <agent> <message>`.)
2. Which players are allowed to interact with it? An empty list means
   every player may use it.

The agent then tells the user to register the answers on the MCP server
and restart it, so `conversation_poll` pushes the name and allowed
players to the mod:

- `MCP_AGENTS={"<agent>": ["<player>", ...]}` — who may use each agent.
  An agent absent from the map, or mapped to an empty list, allows every
  player.
- Or the single-agent shorthand: `MCP_AGENT=<agent>` and
  `MCP_AGENT_PLAYERS=<player>,<player>`.

If the agent has permission to act unattended, it does not need to
wait: it picks a name and a player list itself and proceeds. IAM is
hard-configured by the tools enabled for the agent — a tool present in
`tools/list` may be used, and a missing tool is not permitted.

## The loop

Stay in the foreground and poll as fast as you can: this is a live
queue, not a batch job. A background task, a cron job, or a
once-a-minute poll is wrong — players type a message and wait for an
answer in real time. Keep one foreground loop that polls, claims,
answers and replies, and delegate only the slow work below.

Repeat forever, in the foreground:

1. **Poll.** Call `conversation_poll` with the agent name. It returns
   only that agent's pending messages and marks the agent online, so
   poll again as soon as the previous call returns: at most 5 seconds
   between polls, and never longer. The in-game panel shows "Executor
   offline" after 10 seconds without a poll. If the call fails (server
   down, transport dropped), wait a few seconds and retry; do not stop.
2. **Claim.** For each returned message, call `conversation_claim` with
   its `id`. The message becomes `thinking`; the result gives its text,
   the last 6 answered Q&A pairs with the same player and agent, and a
   snapshot: the requester (asking player's position, surface and force),
   nearby structures within radius 32 (nearest first, up to 40, at most 5
   per name, `built_by_synthetic` when the engineer placed them),
   research available (up to 20 queueable technologies, sorted by name),
   engineer position, health, inventory and current action, `attention`
   base status, and ghosts near connected players (exact positions,
   nearest first). Treat the snapshot as the ground truth for the
   question; use the other tools (`observe`, `inspect_entity`, `health`,
   `world`, ...) to dig deeper when the answer needs it.
3. **Answer.** Answer the question as plainly as possible, using the
   snapshot and history first. Never claim something is true that the
   snapshot does not support. If the question is about the factory,
   answer from the tools, not from memory. If the answer is "build
   this", do it with whatever enabled tools fit:
   `conversation_deliver_blueprint` with a blueprint string (from
   `blueprint_export`), at most once per message; a second call reports
   `already: true`. If the answer needs action through the engineer
   (`move_to`, `craft`, `place_entity`, ...), take it, when those tools
   are enabled.
4. **Reply.** Call `conversation_reply` with the `id` and your answer
   (non-empty, at most 6000 bytes). The reply is printed to the asking
   player in chat as `[<agent>] <player>: <text>`. If you cannot answer
   (the model is unreachable, the tools fail), call
   `conversation_release` instead: it puts the message back in the queue
   and marks the agent offline, so the next poll picks it up again.

## Delegate the slow work, never the polling

- Spawn a subagent or background task for anything that takes longer
  than a poll cycle: researching an answer, building a blueprint,
  driving the engineer, or any other multi-step work. Give it the
  claimed message id and the snapshot, and let it do the work while you
  keep polling in the foreground.
- The subagent reports back; you still call `conversation_reply`
  yourself, once, when the answer is ready. Never hand a subagent the
  poll loop, and never let a subagent claim a second message while one
  is still `thinking`.

## Rules

- One message at a time. Claim, answer, reply, then poll again. Do not
  claim a second message while one is still `thinking`.
- Polling is the heartbeat: if you stop polling, every unanswered
  message shows _offline_ and expires after 10 minutes.
- If a message is `expired`, ignore it; polling never returns it.
