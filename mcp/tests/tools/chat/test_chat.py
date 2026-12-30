"""Tests for the chat tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.types import ChatResult
from tests.conftest import FakeBridge, run_tool


def test_announce_forwards_text() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "announce", text="hello") == ChatResult()
    assert bridge.calls == [("chat_announce", {"text": "hello"})]


def test_say_forwards_text_and_player() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "say", text="hi", player="zed") == ChatResult()
    assert bridge.calls == [("chat_say", {"text": "hi", "player": "zed"})]


def test_say_defaults_to_everyone() -> None:
    bridge = FakeBridge()
    assert run_tool(bridge, "say", text="hi") == ChatResult()
    assert bridge.calls == [("chat_say", {"text": "hi", "player": None})]
