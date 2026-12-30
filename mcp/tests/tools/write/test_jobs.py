"""Tests for the blueprint job write tools: forward operation/params."""

from __future__ import annotations

from tests.conftest import FakeBridge, run_tool


def test_make_blueprint_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "make_blueprint", name="test", entities=[])
    assert bridge.calls == [
        (
            "make_blueprint",
            {"name": "test", "entities": [], "surface": None, "position": None},
        )
    ]


def test_prepare_blueprint_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "prepare_blueprint", job_id=1)
    assert bridge.calls == [("prepare_blueprint", {"job_id": 1, "ref": None})]


def test_deploy_ghosts_forwards() -> None:
    bridge = FakeBridge()
    run_tool(bridge, "deploy_ghosts", job_id=1)
    assert bridge.calls == [
        ("deploy_ghosts", {"job_id": 1, "surface": None, "position": None})
    ]
