"""Tests for the server tools: forward operation/params."""

from __future__ import annotations

import asyncio
lazy from pathlib import Path

import pytest
from fastmcp.exceptions import ToolError
lazy from _pytest.monkeypatch import MonkeyPatch

from automatron_mcp.bridge import BridgeError
from automatron_mcp.server import configure, register_skills, server
from automatron_mcp.types import PingResult
from tests.conftest import FakeBridge, run_tool


def test_bridge_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=BridgeError("boom"))
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    with pytest.raises(ToolError, match="boom"):
        asyncio.run(server.call_tool("automatron_ping", {}))


def test_register_skills_serves_mcp_skills_dir(
    tmp_path: Path, monkeypatch: MonkeyPatch
) -> None:
    skill = tmp_path / "demo"
    skill.mkdir()
    (skill / "SKILL.md").write_text(
        "---\nname: demo\ndescription: Demo skill.\n---\n\n# Demo\n", encoding="utf-8"
    )
    monkeypatch.setenv("MCP_SKILLS_DIR", str(tmp_path))
    register_skills()
    assert len(server.providers) >= 1


def test_register_skills_noop_when_unset(monkeypatch: MonkeyPatch) -> None:
    monkeypatch.delenv("MCP_SKILLS_DIR", raising=False)
    register_skills()  # no error


def test_os_error_wrapped_in_tool_error() -> None:
    bridge = FakeBridge(error=OSError("down"))
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    with pytest.raises(ToolError, match="down"):
        asyncio.run(server.call_tool("get_world", {}))


def test_unset_fields_are_omitted_from_both_blocks() -> None:
    bridge = FakeBridge(
        result={
            "id": "req-1",
            "ok": True,
            "tick": 7,
            "result": {"version": "0.1.0"},
            "error": None,
        }
    )
    configure(bridge)  # type: ignore[ty:invalid-argument-type]
    result = asyncio.run(server.call_tool("automatron_ping", {}))
    assert not result.is_error
    assert result.structured_content == {"version": "0.1.0"}
    assert "null" not in str(result.content)
    assert "factorio_version" not in str(result.content)
    assert "capabilities" not in str(result.content)


def test_output_schema_keeps_declared_fields() -> None:
    tools = asyncio.run(server.list_tools())
    ping = next(t for t in tools if t.name == "automatron_ping")
    schema = ping.output_schema
    assert schema is not None
    assert set(schema["properties"]) == {
        "version",
        "factorio_version",
        "connected_players",
        "capabilities",
    }
    assert schema["type"] == "object"


def test_tool_result_is_model_of_canned_envelope() -> None:
    bridge = FakeBridge(
        result={
            "id": "req-1",
            "ok": True,
            "tick": 7,
            "result": {
                "version": "0.1.0",
                "factorio_version": "2.1.0",
                "connected_players": 1,
                "capabilities": ["ping"],
            },
            "error": None,
        }
    )
    result = run_tool(bridge, "automatron_ping")
    assert isinstance(result, PingResult)
    assert result.version == "0.1.0"
    assert result.factorio_version == "2.1.0"
    assert result.connected_players == 1
    assert result.capabilities == ["ping"]
