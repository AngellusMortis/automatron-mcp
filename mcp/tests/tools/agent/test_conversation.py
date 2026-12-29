"""Tests for the conversation tools: forward operation/params."""

from __future__ import annotations

from automatron_mcp.tools.agent import conversation as agent_conversation
from tests.conftest import FakeBridge, run_tool


def test_register_agent_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "register_agent", agent="zed", players=["angellusmortis"])
    assert bridge.calls == [
        ("register_agent", {"agent": "zed", "players": ["angellusmortis"]})
    ]
    # register_agent updates the module registry; clear it for the poll test.
    agent_conversation._REGISTRY.clear()  # noqa: SLF001


def test_conversation_poll_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "conversation_poll", agent="zed")
    assert bridge.calls == [
        (
            "conversation_poll",
            {
                "agent": "zed",
                "llm_ok": True,
                "registry": {"zed": []},
            },
        )
    ]


def test_conversation_claim_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "conversation_claim", id=7)
    assert bridge.calls == [("conversation_claim", {"id": 7})]


def test_conversation_release_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "conversation_release", id=7)
    assert bridge.calls == [("conversation_release", {"id": 7})]


def test_conversation_reply_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "conversation_reply", id=7, text="phase 0")
    assert bridge.calls == [("conversation_reply", {"id": 7, "text": "phase 0"})]


def test_conversation_deliver_blueprint_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "conversation_deliver_blueprint", id=7, data="0e...")
    assert bridge.calls == [
        ("conversation_deliver_blueprint", {"id": 7, "data": "0e...", "label": None})
    ]
