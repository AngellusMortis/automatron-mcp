"""Tests for the control write tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import SaveGameResult
from tests.conftest import FakeBridge, run_tool


def test_save_game_forwards_no_params() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "save_game") == SaveGameResult()
    assert bridge.calls == [("save_game", None)]
