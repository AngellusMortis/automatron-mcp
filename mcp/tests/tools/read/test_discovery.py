"""Tests for the discovery tools: prompts and skills, no RCON."""

from __future__ import annotations

lazy from pathlib import Path

import pytest
from fastmcp.exceptions import ToolError

from automatron_mcp import server as server_module
from automatron_mcp.types import PromptResult, PromptsResult, SkillResult, SkillsResult
from tests.conftest import FakeBridge, run_tool


def test_list_prompts_returns_conversation_executor() -> None:
    result = run_tool(FakeBridge(), "list_prompts")
    assert isinstance(result, PromptsResult)
    by_name = {entry.name: entry for entry in result.prompts}
    assert "conversation_executor" in by_name
    assert by_name["conversation_executor"].scope == "agent"
    assert by_name["conversation_executor"].description.startswith("Scope: agent.")
    assert [entry.name for entry in result.prompts] == sorted(by_name)


def test_get_prompt_returns_text() -> None:
    result = run_tool(FakeBridge(), "get_prompt", name="conversation_executor")
    assert isinstance(result, PromptResult)
    assert result.name == "conversation_executor"
    assert "conversation_poll" in result.text


def test_get_prompt_unknown_errors() -> None:
    with pytest.raises(ToolError, match="Unknown prompt"):
        run_tool(FakeBridge(), "get_prompt", name="nope")


def test_list_skills_unset_dir_is_empty(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(server_module, "_SKILLS_DIR", None)
    result = run_tool(FakeBridge(), "list_skills")
    assert isinstance(result, SkillsResult)
    assert result.skills == []


def test_list_skills_reads_frontmatter(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    skill = tmp_path / "play-factorio"
    (skill / "tool_rules").mkdir(parents=True)
    (skill / "SKILL.md").write_text(
        '---\nname: play-factorio\ndescription: "Play Factorio"\n---\n',
        encoding="utf-8",
    )
    (skill / "tool_rules" / "observe.md").write_text("# observe\n", encoding="utf-8")
    monkeypatch.setattr(server_module, "_SKILLS_DIR", tmp_path)
    result = run_tool(FakeBridge(), "list_skills")
    assert isinstance(result, SkillsResult)
    assert [(s.name, s.description) for s in result.skills] == [
        ("play-factorio", "Play Factorio")
    ]


def test_get_skill_reads_files(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    skill = tmp_path / "play-factorio"
    (skill / "tool_rules").mkdir(parents=True)
    (skill / "SKILL.md").write_text("# skill\n", encoding="utf-8")
    (skill / "tool_rules" / "observe.md").write_text("# observe\n", encoding="utf-8")
    monkeypatch.setattr(server_module, "_SKILLS_DIR", tmp_path)
    result = run_tool(FakeBridge(), "get_skill", name="play-factorio")
    assert isinstance(result, SkillResult)
    assert result.text == "# skill\n"
    result = run_tool(
        FakeBridge(),
        "get_skill",
        name="play-factorio",
        path="tool_rules/observe.md",
    )
    assert isinstance(result, SkillResult)
    assert result.text == "# observe\n"


def test_get_skill_rejects_parent_path(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    (tmp_path / "play-factorio").mkdir()
    (tmp_path / "play-factorio" / "SKILL.md").write_text("#\n", encoding="utf-8")
    monkeypatch.setattr(server_module, "_SKILLS_DIR", tmp_path)
    with pytest.raises(ToolError, match="must stay inside"):
        run_tool(FakeBridge(), "get_skill", name="play-factorio", path="../other.md")
    with pytest.raises(ToolError, match="Unknown file"):
        run_tool(FakeBridge(), "get_skill", name="play-factorio", path="nope.md")
    with pytest.raises(ToolError, match="Unknown skill"):
        run_tool(FakeBridge(), "get_skill", name="nope")
