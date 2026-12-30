"""
Prompt packages, grouped by scope like the tools they instruct.

Leaf modules define plain functions decorated with
``@register(scope=..., kind="prompt")``; nothing is added to the
server until ``scopes.set_tools`` runs.
"""

from __future__ import annotations

from . import agent, read

__all__ = ["agent", "read"]
