"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_execute_lua_uses_bridge_lua() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "execute_lua", code="return 1") == "lua-result"
    assert bridge.lua_calls == ["return 1"]
    assert bridge.calls == []
