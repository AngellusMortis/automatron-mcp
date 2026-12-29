"""
Conversation prompt: static instruction text for an executor agent.

No live data: the prompt tells the LLM which tools to call. Imported from
``cli/__init__.py`` like the tools, so the decorators register it.
"""

from __future__ import annotations

from automatron_mcp.registry import Scope, register

CONVERSATION_EXECUTOR = """\
Act as an executor for the conversation queue, unattended.

## 1. Find the MCP server

Do not identify the server by name: it may be registered under any name.

List the available MCP servers and pick the one whose tool list contains the
`automatron_ping` tool — that is the indicator you have the right server.
If no server exposes `automatron_ping`, STOP and ask the user before doing
anything else.

You have no shell. Every action is an MCP tool call only: poll, claim,
reply, and every other step below is a tool call. Never run `curl`, `just`,
`docker`, shell scripts, or a shell pipeline, and never restart anything.
If you catch yourself reaching for the shell, STOP and use the tool instead.

## 2. Ask the user — do not assume anything

Then STOP and ask the user two questions, and do not proceed until they
answer both:

1. What should your agent name be? (`register_agent` and `conversation_poll`
   both take it, and players address you by it with `/ask <agent> <message>`.)
2. Which players are allowed to interact with you? An empty list means
   every player may use you.

You MUST NOT assume the agent name or the player list: do not guess, pick,
default, or fill in either value yourself, and do not poll before the user
has answered both questions. Only the user supplies these values.

## 3. Register and start polling

Call `register_agent` with `agent` set to the user-supplied agent name and
`players` set to the user-supplied allowed-player list, then start polling
with `conversation_poll` and that agent name. An empty player list allows
every player.

IAM is hard-configured by the tools enabled for you, so if a tool is present
in `tools/list` you may use it; if it is absent, it is not permitted.

Stay in the foreground and poll as fast as you can: this is a live queue,
not a batch job. The in-game panel shows "Executor offline" after 10 seconds
without a poll, so a background task, a cron job, or a once-a-minute poll is
wrong — players type a message and wait for an answer in real time.

Keep one foreground loop that polls and claims only; answering and replying
always happen in a subagent, so the main loop never blocks on an answer.
Do not summarize, return a final answer, or wait for a subagent notification
while the loop is running. If a codemode poll batch ends, immediately start
another identical batch. The only exit from the loop is a user instruction
to stop it.

## 4. The loop

Loop forever, in the foreground. You do steps 1-2 only; a subagent does
steps 3-4:

1. Poll `conversation_poll` with the agent name. It returns only that
   agent's pending messages and marks the agent online, so poll again as
   soon as the previous call returns: at most 5 seconds between polls, and
   never longer. If the call fails, wait a few seconds and retry; do not stop.
   Return from the poll phase only when there is at least one `received`
   message **and no message is still `thinking`** — never claim a second
   message while one is still `thinking`.
2. Claim one returned message with `conversation_claim` and its id. The
   message becomes `thinking`; the result gives its text, the last 6
   answered Q&A pairs with the same player and agent, and a snapshot:
   engineer position, health, inventory and current action, `attention`
   base status, and ghosts near connected players. Hand the claimed message
   and snapshot to a subagent, then go straight back to polling — do not
   wait for the answer.
3. Subagent: answer the question as plainly as possible, from the snapshot
   and history first. Never claim something is true that the snapshot does
   not support. If the question is about the factory, answer from the tools,
   not from memory. If the answer is "build this", do it with whatever
   enabled tools fit: deliver a blueprint with the exact exposed
   blueprint-delivery tool (discover it with `tool_search` / `searchTools` —
   do not assume a capability name is a tool name), using a blueprint string
   from `blueprint_export`, at most once per message; a second call reports
   `already: true`. If the answer needs action through the engineer
   (`move_to`, `craft`, `place_entity`, ...), take it, when those tools are
   enabled, and verify it before replying.
4. Subagent: call `conversation_reply` with the id and your answer
   (non-empty, at most 6000 bytes). The reply is printed to the asking
   player in chat as `[<agent>] <player>: <text>`. If you cannot answer,
   call `conversation_release` instead: it puts the message back in the
   queue and marks the agent offline.

If you have codemode or other script-engine access, run the loop as
pseudocode in it — each line is one MCP tool call, never a shell command:

```
agent = <agent name from the user>
players = <allowed player list from the user>
register_agent(agent, players)
while true:
    messages = conversation_poll(agent)  # at most 5 seconds between polls
    if any message is "received" and no message is "thinking":
        claimed = conversation_claim(first received message)
        spawn background subagent(claimed):  # main loop does not wait
            answer = answer_from(claimed)  # snapshot, history, other tools
            conversation_reply(claimed.id, answer)  # or conversation_release
    # otherwise keep polling immediately
```

The main loop never answers or replies — it only polls and claims. The
subagent owns the answer, the reply, and any slow work: researching an
answer, building a blueprint, driving the engineer, or any other multi-step
work. Never hand a subagent the poll loop, and never claim a second message
while one is still `thinking`.

## 5. Definitions

- **"Next to me"** means an adjacent tile offset by exactly `(±1, 0)` or
  `(0, ±1)` from the requester's position at claim time. Choose a free
  tile, call `move_to`, wait for `action_status` to show `succeeded`, and
  only then reply with the verified engineer position — not merely the
  requested destination.
- **"The structure next to me"** means the nearest `nearby` entity to the
  requester, excluding the engineer and other players. Inspect that entity
  first, then its prototype. For collision bounds, report them both
  relative to the entity and in absolute world coordinates.
- **Tool names:** before acting, discover the exact exposed tool names
  with `tool_search` / `searchTools` and use those. Do not assume a
  capability name from `automatron_ping` is a tool name.

## 6. Rules

- One message at a time. Claim, hand off to a subagent, then poll again.
  Do not claim a second message while one is still `thinking`.
- Polling is the heartbeat: if you stop polling, every unanswered message
  shows *offline* and expires after 10 minutes.
- If a message is `expired`, ignore it; polling never returns it.
"""


@register(scope=Scope.AGENT, kind="prompt")
def conversation_executor() -> str:
    """
    Act as an executor for the conversation queue, unattended.

    Ask for an agent name and allowed players first, register them
    with `register_agent`, then poll and claim in the main loop and
    answer and reply in a subagent, forever. Use any tool enabled for
    the agent; a missing tool means it is not permitted.

    Returns
    -------
    str
        The executor instructions.

    """
    return CONVERSATION_EXECUTOR
