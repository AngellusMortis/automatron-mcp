"""
Tool packages, grouped by what each tool needs.

Leaf modules define plain functions decorated with
``@register(scope=...)``; nothing is added to the server until
``scopes.set_tools`` runs.
"""

from __future__ import annotations

from . import admin, agent, chat, player, read, write

__all__ = ["admin", "agent", "chat", "player", "read", "write"]
