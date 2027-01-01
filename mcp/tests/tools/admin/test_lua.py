"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import LuaResult
from tests.conftest import FakeBridge, run_tool


def test_execute_lua_uses_bridge_lua() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "execute_lua", code="return 1") == LuaResult(
        text="lua-result"
    )
    assert bridge.lua_calls == ["return 1"]
    assert bridge.calls == []


def test_execute_lua_reports_first_call_on_fresh_save() -> None:
    """First Lua command on a fresh save is rejected, not run."""
    bridge = FakeBridge()
    # Empty response = Factorio rejected the command (achievements enabled).
    bridge.lua = lambda code: _empty(bridge, code)  # type: ignore[method-assign]
    result = run_tool(bridge, "execute_lua", code="return 1")
    assert isinstance(result, LuaResult)
    assert "STOP" in result.text
    assert "Do NOT re-run" in result.text
    assert "disable achievements" in result.text
    assert bridge.lua_calls == ["return 1"]  # not re-run


async def _empty(bridge: FakeBridge, code: str) -> str:
    bridge.lua_calls.append(code)
    return ""
