"""
Agent registry: which players may use which conversation agent.

``MCP_AGENTS`` is a JSON object mapping an agent name to the player
usernames allowed to use it, e.g. ``{"zed": ["angellusmortis"]}``. An agent
absent from the map, or mapped to an empty list, allows every player.
``MCP_AGENT`` / ``MCP_AGENT_PLAYERS`` (comma-separated) declare a
single agent in one pair of variables. The registry is pushed to the
mod by ``conversation_poll`` so the in-game UI can list only the
agents a player has access to.
"""

from __future__ import annotations

import json
import os
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from collections.abc import Mapping


def agents_from_env(
    environ: Mapping[str, str] | None = None,
) -> dict[str, list[str]]:
    """
    Read the agent registry from the environment.

    Parameters
    ----------
    environ : Mapping[str, str] | None, optional
        Environment mapping to read; defaults to ``os.environ``.

    Returns
    -------
    dict[str, list[str]]
        Agent name to allowed player usernames. Empty means unrestricted.

    Raises
    ------
    ValueError
        If ``MCP_AGENTS`` is not a JSON object of string lists.

    """
    env = os.environ if environ is None else environ
    raw = env.get("MCP_AGENTS", "")
    registry: dict[str, list[str]] = {}
    if raw:
        parsed = json.loads(raw)
        if not isinstance(parsed, dict) or not all(
            isinstance(players, list) and all(isinstance(p, str) for p in players)
            for players in parsed.values()
        ):
            msg = "MCP_AGENTS must be a JSON object mapping agent names to player lists"
            raise ValueError(msg)
        registry.update({str(name): list(players) for name, players in parsed.items()})
    name = env.get("MCP_AGENT", "")
    if name:
        players = [
            p.strip() for p in env.get("MCP_AGENT_PLAYERS", "").split(",") if p.strip()
        ]
        registry.setdefault(name, players)
    return registry


def registry_for_poll(
    registry: dict[str, list[str]], agent: str
) -> dict[str, list[str]]:
    """
    Return the registry entry for one agent, for ``conversation_poll``.

    Parameters
    ----------
    registry : dict[str, list[str]]
        The full agent registry from :func:`agents_from_env`.
    agent : str
        The agent being polled.

    Returns
    -------
    dict[str, list[str]]
        A single-entry registry, empty list when unrestricted.

    """
    return {agent: registry.get(agent, [])}
