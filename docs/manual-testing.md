# Manual Testing

Some features can only be exercised by a human at a Factorio client: a GUI
panel, a console command, or a full loop from an in-game message to an MCP
agent's answer. The automated suites cannot cover them:

- `just test mod` runs headless in the test container: no client, no display,
  no human. It can assert that a panel frame exists, not that it looks right,
  drags, or scrolls.
- `just test mcp` and `just test e2e --ci` run the MCP server against a
  headless server: no player ever opens a panel or types a command.

Everything not listed under **Automated coverage** below needs a human. This
page lists the gaps and a test plan for each feature. It is updated in the
same commit as any change that touches one of these features; see
`AGENTS.md`.

## Automated coverage

What the automated suites already prove, so manual testing does not repeat it:

- The conversation queue routes a poll to only the asked agent's messages, a
  panel lists only the player's agents, and claim, reply and release move a
  message through its states (`mod/test/test_conversation.lua`).
- `request_camera_shot` sends the right parameters
  (`mcp/tests/tools/read/test_camera.py`).
- The Automatron panel opens and closes, Allow remote shots toggles and blocks
  a second volunteer, the preset and size handlers persist, `camera_shot`
  reports `no-viewer`, `invalid`, `queued` and `cooldown`, the status section
  shows no data without an eligible engineer and refreshes on tick, and
  leaving keeps consent while removal revokes it
  (`mod/test/test_automatron.lua`).
- The tool count and `shoot_at` are exercised end-to-end
  (`mcp/tests/integration/test_ping.py`, `mcp/tests/integration/test_actions.py`).

What they do not prove is everything in the sections below.

## Setup

Start both containers once and keep them running for the whole session:

```sh
docker compose up -d mcp server
```

This starts the MCP server (Streamable HTTP on `http://127.0.0.1:8000/mcp`,
auth token `test123`) and a Factorio server with the mod loaded (game port
`34197/udp`, RCON on `27015`). The MCP server reaches the Factorio server
over the compose network, so a tool call only works while both containers
are up. Do not restart either container between test plans: a restart of
`mcp` loses every user token minted by `/automatron token`, and a restart of
`server` drops every connected player.

Join the game from a Factorio client: Multiplayer → Join game → address
`127.0.0.1:34197` (server name _Automatron MCP_). The save persists in
`.runtime/server`; `just wipe-save` resets it.

Agent registration is read from the environment when the `mcp` container
starts, so set it before the first `up` — in a `.env` file or the shell:

```sh
MCP_AGENTS='{"zed": ["<player>"]}' docker compose up -d mcp server
```

`MCP_AGENTS` maps an agent name to the player usernames allowed to use it;
an agent absent from the map, or mapped to an empty list, allows every
player. Changing it recreates only the `mcp` container
(`docker compose up -d mcp`); the Factorio server keeps running.

Three subcommands on the `automatron` CLI stand in for an MCP client, so
the test plans below can run without Zed. They all talk to
`http://127.0.0.1:8000/mcp` and send the `test123` Bearer token, so they
work against the compose `mcp` container as-is:

- `just probe` (`automatron probe`) runs `initialize`, `tools/list`, then
  `tools/call` for `health` and `automatron_ping`. Use it to confirm the
  server is up before testing a panel.
- `just executor` (`automatron executor`) polls as an agent, claims each
  pending message, waits `-w` / `--wait` seconds (default 2) so the
  message stays `thinking` (pending) while you test the queue length,
  then replies. One Streamable HTTP session is kept for the whole run;
  only a dropped session re-initializes. Options: `--agent` (default
  `zed`), `-i` / `--interval` (poll interval, default 2s), `--reply`
  (reply text). Kill it with Ctrl+C to watch the panel switch to
  _Executor offline_. The chat reply is printed as
  `[<agent>] <player>: <text>`, so use a distinct agent name per run to
  tell executors apart.
- `just camera` (`automatron camera`) calls `request_camera_shot` every
  `--interval` seconds (default 10) and prints each status and tick, so
  you can click _Allow remote shots_ and watch `no-viewer` become
  `queued`. The PNG itself is written to your client's
  `script-output/automatron/latest.png`; the script cannot fetch
  it. Options: `--preset` (unset uses the volunteer's saved settings).

## Conversation panel (`/ask gui`)

### Gaps

- Opening and closing the panel: toggle, Esc, the X button, the mod
  button bar _Conversation_ button, dragging the title bar, and closing
  when the player leaves the game or the mod is reloaded.
- The mod button bar button: present on join, toggles the panel, shows
  its pressed state while the panel is open, and is removed on leave. It
  sits in the top-center mod button bar, not the top-left corner. Its
  icon is the orange speech bubble (`automatron_icon_conversation`).
- The per-player _Conversation button_ setting (Mod settings → Player,
  per-player, default on): turning it off hides the button immediately,
  and `/ask gui` still opens the panel.
- The status line: _Executor online_, _Executor offline for ..._, and
  _No agents are set up yet_, including the switch from online to offline
  after the executor stops polling.
- The history: the player's own messages and answers only, labelled
  _received_, _thinking_, _answered_, _offline_ or _expired without answer_;
  messages to agents the player may not use stay hidden.
- The agent picker, _Send_, Enter in the input field, and the _Copy log_
  popup (Ctrl+C).
- Refresh behaviour: the history redraws when a message changes state but
  does not lose its scroll position or the text being typed.
- Persistence: save and reload with the panel open.

### Test plan

1. Run `/ask gui` with no executor running. Expected: the panel opens and
   the status line says no agents are set up yet.
2. Run `just executor` in another terminal, then run `/ask gui` again.
   Expected: the status line says _Executor online_ and the picker lists
   only agents this player may use.
3. Type a message, press Enter, then _Send_ with another. Expected: both
   appear in the history as _received_, then _thinking_ once claimed, then
   _answered_ with the reply, and the input field clears.
4. Stop the executor (Ctrl+C) and wait 10 seconds. Expected: the status
   line switches to _Executor offline_ and unanswered messages show
   _offline_.
5. Open the panel, scroll the history, and wait for a state change.
   Expected: the panel redraws without losing the scroll position or typed
   text.
6. Click _Copy log_, press Ctrl+C, and paste elsewhere. Expected: the
   pasted text is the player's conversation, in order.
7. Close the panel with Esc, with the X button, and by running `/ask gui`
   again. Expected: the panel disappears each time.
8. Click the mod button bar _Conversation_ button twice. Expected: the
   panel opens then closes, and the button shows pressed only while it is
   open.
9. Leave and rejoin the game. Expected: exactly one mod button bar
   button, and the panel stays closed.
10. Save and reload with the panel open. Expected: the panel is gone and
    the conversation history is intact.
11. Turn off _Conversation button_ in the Mod settings (Player section).
    Expected: the button disappears at once; `/ask gui` still opens the
    panel. Turn it back on. Expected: the button returns at once.

## Asking an agent (`/ask <agent> <message>`)

### Gaps

- Refusals printed to the player: empty message, more than 500 characters,
  a second message within 2 seconds, and a full queue of 5 pending
  messages.
- A message is kept for 10 minutes and then expires unanswered.
- The history keeps only the last 30 messages.
- The queue survives save and reload.

### Test plan

1. Run `/ask <agent>` with no message. Expected: the player is told to
   write a message.

2. Ask with this message (558 characters, over the 500 limit):

    ```text
    Please check the factory and tell me the status of every machine, belt, inserter, pipe, tank, boiler, generator, solar panel, accumulator, radar, turret, wall, gate, rail, station, train, furnace, assembler, lab, miner, chest, splitter, underground belt, power pole, and logistic point, then summarize what is broken, what is starved, what is overfull, and what should be built next in the base. Please also list every recipe in use, every technology researched, and every force setting, and repeat the whole report twice so I can be sure nothing was missed.
    ```

    Expected: a _too long_ refusal and nothing queued.

3. Ask twice in quick succession. Expected: the second is refused with a
   _Wait 2 seconds_ message.

4. Run `just executor -w 30` so each claim stays pending 30s, queue 5
   messages for that agent, then a sixth. Expected: the sixth is refused
   as _Queue full_.

5. Queue a message and wait 10 minutes without polling. Expected: the
   message expires and no longer shows as pending.

6. Ask more than 30 messages over time, then save and reload. Expected:
   only the last 30 remain, in order.

## Executor loop (MCP tools)

### Gaps

- `conversation_poll` returns only the polled agent's pending messages,
  including when two agents and two players are in play.
- `conversation_claim` returns the last 6 answered question and answer
  pairs and a snapshot of the engineer and base.
- `conversation_release` puts a message back and marks the agent offline.
- `conversation_reply` prints the answer to the asking player, and only
  while they are connected.
- `conversation_deliver_blueprint` drops one blueprint into the asking
  player's inventory, once per message, and refuses a full inventory, a
  disconnected player, or an invalid blueprint.
- `conversation_claim` returns the chat context: the
  requester, nearby structures, research available and exact ghost
  positions.

### Test plan

1. With two agents registered for different players (set `MCP_AGENTS`
   before the first `up`, see **Setup**), ask each agent a question.
   Expected: polling one agent returns only its own message.
2. Run `just executor -w 30 --agent zed` and ask `zed` a question.
   Expected: the executor claims it, holds it 30s (the panel shows
   _thinking_), then replies and the answer appears in the player's chat
   as `[zed] <player>: <text>` and in the panel.
3. Release the message. Expected: it returns to the queue and the panel
   shows the agent offline.
4. Reply to a claimed message. Expected: the answer appears in the
   player's chat and in the panel.
5. Deliver a blueprint to a claimed message twice. Expected: the
   inventory gains one blueprint; the second delivery reports it as
   already delivered.
6. Ask a question while standing next to a structure. Expected:
   `conversation_claim` names the requester, lists the nearby
   structure in `nearby` (with `built_by_synthetic` when the engineer
   placed it), and lists queueable research in `research_available`.
7. Fill the asking player's inventory, then deliver. Expected: delivery
   fails and the message stays claimed.

## User token popup (`/automatron token`)

### Gaps

- The token GUI: the popup appears for the requesting player only, the
  token text box is selectable/highlightable and copyable with Ctrl+C,
  and the expiration label shows the ISO 8601 string.
- The token works as a Bearer token against the MCP server, and a
  second `/automatron token` replaces the first.

### Test plan

1. Run `/automatron token read` in the client. Expected: a popup with a
   read-only token text box and an expiration label within a few seconds.

2. Select the token text and press Ctrl+C, then paste it elsewhere.
   Expected: the pasted text is the token.

3. Test the token with `curl`. Only the HTTP status matters: the body
   is a `tools/list` response and is far too long to read by eye. Save
   the token as `$TOKEN` first, then run each command and check the
   single printed status number:

    ```sh
    # no token: 401
    curl -sS -o /dev/null -w '%{http_code}\n' -X POST http://127.0.0.1:8000/mcp \
      -H 'Content-Type: application/json' \
      -H 'Accept: application/json, text/event-stream' \
      -d '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'

    # wrong token: 401
    curl -sS -o /dev/null -w '%{http_code}\n' -X POST http://127.0.0.1:8000/mcp \
      -H 'Content-Type: application/json' \
      -H 'Accept: application/json, text/event-stream' \
      -H 'Authorization: Bearer bogus' \
      -d '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'

    # the token from the popup: 200
    curl -sS -o /dev/null -w '%{http_code}\n' -X POST http://127.0.0.1:8000/mcp \
      -H 'Content-Type: application/json' \
      -H 'Accept: application/json, text/event-stream' \
      -H "Authorization: Bearer $TOKEN" \
      -d '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
    ```

    Expected: `401`, `401`, then `200`.

4. Run `/automatron token read` again. Expected: the old token prints `401`
   and the new one prints `200` with the same `curl` commands.

## Automatron panel (`/automatron` and `request_camera_shot`)

### Gaps

- The panel follows the engineer and hides its inset on small displays.
- Preset and size selection, and the panel's reaction to a display scale
  or resolution change.
- Volunteering: a shot requested by the server only runs on a volunteer's
  client, with their consent.
- The `request_camera_shot` statuses: `queued`, `invalid`, `no-viewer`,
  `cooldown` (300 ticks since the last remote shot, 60 since the
  volunteer's last shot) and `not-visible`.
- `on_gui_click` can never be raised through script, so the real event
  path (not a direct `automatron.gui_click` call) is the only way to catch a
  duplicate `script.on_event` registration overwriting `automatron.gui_click`:
  every panel button — Close, Allow remote shots, Save local PNG, Refresh —
  must work, and the Allow caption must flip to "Stop allowing remote
  shots".
- The screenshot itself: it is written to the volunteer's client and is
  not blank or fogged.
- The panel survives the engineer dying and respawning.
- The status section: the health bar, current action and item count track
  the engineer live, and the section is empty while no eligible engineer
  exists.
- The mod button bar Automatron button: present on join, toggles the panel,
  shows its pressed state while the panel is open, and is removed on
  leave. It sits in the top-center mod button bar, next to the
  _Conversation_ button.
- The per-player _Automatron Automatron button_ setting (Mod settings →
  Player, per-player, default on): turning it off hides the button
  immediately, and `/automatron` still opens the panel.

### Test plan

1. Click the mod button bar Automatron button twice. Expected: the panel
   opens then closes, and the button shows pressed only while it is
   open.
2. Run `/automatron` and click every icon. Expected: the top-right
   close button closes the panel; the remote icon flips between on and off
   and sticks; Save and Refresh act on the panel.
3. Run `/automatron` and watch the engineer move. Expected: the panel
   follows and the inset stays on screen.
4. Run `just camera` in another terminal, then volunteer in the panel.
   Expected: the script prints `no-viewer` until you click _Allow remote
   shots_, then `queued`, and a screenshot appears in your client's
   `script-output/automatron/latest.png`.
5. Turn off _Automatron Automatron button_ in the Mod settings (Player
   section). Expected: the button disappears at once; `/automatron`
   still opens the panel. Turn it back on. Expected: the button returns
   at once.
6. Request a second shot immediately (or wait less than 300 ticks).
   Expected: `cooldown`.
7. Request with an unknown preset (`just camera --preset bogus`).
   Expected: `invalid`.
8. Stop volunteering, then request again. Expected: `no-viewer`.
9. Kill the engineer, then watch the panel. Expected: the panel shows the
   engineer as dead until respawn, then follows again.
10. Watch the status section below the live view. Expected: the health
    bar, the current action and the item count update as the engineer
    acts and takes damage; with no eligible engineer the section is
    empty.
