"""
Advice prompts: static instruction text for planning the factory.

No live data: the prompts tell the LLM which tools to call, and to
read the tools' results before recommending anything. Imported from
``cli/__init__.py`` like the tools, so the decorators register them.
"""

from __future__ import annotations

from automatron_mcp.registry import Scope, register

RECOMMEND_RESEARCH = """\
Recommend what to research next, from live game state only.

## 1. Read the state first

- `research` — what is finished, what is in progress, and what is
  queued. Do not recommend a technology already finished or running.
- `production_stats` — what the base actually produces and consumes.
  A technology that needs an ingredient the base does not make is a
  bad recommendation until that ingredient exists.
- `attention` — power, ghosts, deconstruction, and machine state.
  A base short of power or full of ghosts needs infrastructure
  before a new technology.
- `memory_metrics` — research queue, players, chunk counts. Confirm
  the queue is not already saturated.

## 2. Rank by what unlocks the next bottleneck

Recommend in this order, and say why for each:

1. The technology that unblocks the next production goal the base
   is visibly working toward (from `production_stats`).
2. The technology that fixes the worst live problem: power
   (`attention`), throughput, or defense (`inspect_threats`).
3. Only then, quality-of-life and speed technologies.

## 3. Present it

- Name at most three technologies, best first.
- For each: what it unlocks, what it costs (from `list_recipes`
  ingredients and `research` state), and what must be true before
  starting it.
- State what you checked. Never claim a technology is available,
  finished, or affordable that a tool result did not show.
"""

WHAT_TO_BUILD_NEXT = """\
Decide what to build next, from live game state only.

## 1. Read the state first

- `attention` — base status: machines, power, ghosts, deconstruction.
- `production_stats` — production and consumption per item. A
  persistent deficit is the build order, not a guess.
- `observe` — what is already placed near the engineer and where
  free space is. Do not propose building on occupied ground.
- `list_recipes` — real ingredients, products, and energy for any
  recipe you propose. Never invent a recipe or its cost.
- `plan_production` — for a candidate item and rate, check the
  plan is feasible before recommending it.

## 2. Choose one thing, in this order

1. Fix the worst live problem first: power shortfall, a stuck
   inserter or belt (`inspect_transport`), a defense gap
   (`inspect_defenses`), or a deficit item from `production_stats`.
2. Then the smallest build that closes the next deficit.
3. Only then, expansion: new machines, a new resource patch
   (`inspect_resources`), or a new belt line.

## 3. Present it

- One build, not a list. Name the item, the machine, and where.
- Give the rate and the ingredients, from `plan_production` and
  `list_recipes` — never from memory.
- Say what you checked and what would change the answer.
"""

BRIEF_FOR_NEW_PLAYER = """\
Brief a new player on the factory, from live game state only.

## 1. Read the state first

- `get_world` — surfaces, players, forces, game speed.
- `get_player_status` — the engineer: position, health, inventory,
  current action.
- `attention` — base status: machines, power, ghosts, deconstruction.
- `production_stats` — what the base produces and consumes.
- `research` — what is finished and what is in progress.

## 2. Write the brief

Four short sections, in this order:

1. **Where you are** — surface, position, health, and what the
   engineer is doing (`get_player_status`).
2. **What the base does** — the top producers and consumers from
   `production_stats`, and the state of power and machines from
   `attention`.
3. **What is in progress** — research running and queued, and any
   ghosts or deconstruction pending.
4. **What needs doing** — the single most urgent thing, from the
   deficits above, and the one tool that would fix it.

## 3. Rules

- Plain language. No internal names unless the player used one.
- State only what a tool result showed. If a tool did not answer,
  say so instead of guessing.
"""


@register(scope=Scope.READ, kind="prompt")
def recommend_research() -> str:
    """
    Recommend what to research next, from live game state.

    Read `research`, `production_stats`, `attention`, and
    `memory_metrics` first, then rank technologies by what unblocks
    the next bottleneck. No live data: the prompt tells the LLM
    which tools to call.

    Returns
    -------
    str
        The research recommendation instructions.

    """
    return RECOMMEND_RESEARCH


@register(scope=Scope.READ, kind="prompt")
def what_to_build_next() -> str:
    """
    Decide what to build next, from live game state.

    Read `attention`, `production_stats`, `observe`, `list_recipes`,
    and `plan_production` first, then pick one build that closes
    the next deficit. No live data: the prompt tells the LLM which
    tools to call.

    Returns
    -------
    str
        The build-next instructions.

    """
    return WHAT_TO_BUILD_NEXT


@register(scope=Scope.READ, kind="prompt")
def brief_for_new_player() -> str:
    """
    Brief a new player on the factory, from live game state.

    Read `get_world`, `get_player_status`, `attention`,
    `production_stats`, and `research` first, then write a
    four-section brief. No live data: the prompt tells the LLM
    which tools to call.

    Returns
    -------
    str
        The new-player brief instructions.

    """
    return BRIEF_FOR_NEW_PLAYER
