"""Tests for the admin control tools: forward operation/params."""

from __future__ import annotations

from typing import Any

from tests.conftest import FakeBridge, run_tool


def _execute_kwargs(**kwargs: Any) -> dict[str, Any]:  # noqa: ANN401
    """Build the kwargs dict: `name` collides with run_tool's positional."""
    return kwargs


def test_execute_command_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "execute_command", **_execute_kwargs(name="c", parameter="hello"))
    assert bridge.calls == [("execute_command", {"name": "c", "parameter": "hello"})]


def test_execute_command_parameter_defaults_to_none() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "execute_command", **_execute_kwargs(name="c"))
    assert bridge.calls == [("execute_command", {"name": "c", "parameter": None})]


def test_set_game_speed_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "set_game_speed", speed=2.5)
    assert bridge.calls == [("set_game_speed", {"speed": 2.5})]


def test_set_tick_paused_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "set_tick_paused", tick_paused=True)
    assert bridge.calls == [("set_tick_paused", {"tick_paused": True})]
