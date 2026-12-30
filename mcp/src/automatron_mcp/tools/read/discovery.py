"""
Discovery tools: prompts and skills, read from the Python process.

No Lua, no RCON round-trip: both pairs are static. Prompts come
from ``REGISTRY`` (populated at import, so a new prompt appears
without touching this module) and skills are read from the
captured ``MCP_SKILLS_DIR`` on each call, so edits show up
without a restart. Discovery works with the game offline.
"""

from __future__ import annotations

from pathlib import Path

from fastmcp.exceptions import ToolError

from automatron_mcp import server as _server
from automatron_mcp.registry import REGISTRY, Scope, register
from automatron_mcp.types import (
    PromptEntry,
    PromptResult,
    PromptsResult,
    SkillEntry,
    SkillResult,
    SkillsResult,
)


@register(scope=Scope.READ)
async def list_prompts() -> PromptsResult:
    """
    List every prompt, sorted by name, with scope and description.

    Returns
    -------
    PromptsResult
        The prompt entries.

    """
    entries = sorted(
        (entry for entry in REGISTRY.values() if entry.kind == "prompt"),
        key=lambda entry: entry.operation,
    )
    return PromptsResult(
        prompts=[
            PromptEntry(
                name=entry.operation,
                scope=entry.scope.value,
                description=entry.description,
            )
            for entry in entries
        ]
    )


@register(scope=Scope.READ)
async def get_prompt(name: str) -> PromptResult:
    """
    Return one prompt's static text, by name.

    Returns
    -------
    PromptResult
        The prompt's name and text.

    Raises
    ------
    ToolError
        If ``name`` is not a registered prompt.

    """
    entry = REGISTRY.get(name)
    if entry is None or entry.kind != "prompt":
        known = ", ".join(
            sorted(e.operation for e in REGISTRY.values() if e.kind == "prompt")
        )
        msg = f"Unknown prompt {name!r}; known prompts: {known}"
        raise ToolError(msg)
    return PromptResult(name=name, text=entry.fn())


def _frontmatter_description(text: str) -> str:
    """Read the ``description`` line of a SKILL.md frontmatter block."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return ""
    for line in lines[1:]:
        if line.strip() == "---":
            return ""
        if line.startswith("description:"):
            return line.removeprefix("description:").strip().strip('"').strip("'")
    return ""


def _skill_dirs() -> list[Path]:
    root = _server.skills_dir()
    if root is None or not root.is_dir():
        return []
    return sorted(
        (d for d in root.iterdir() if d.is_dir() and (d / "SKILL.md").is_file()),
        key=lambda d: d.name,
    )


@register(scope=Scope.READ)
async def list_skills() -> SkillsResult:
    """
    List every skill, with its frontmatter description.

    Returns an empty list when no skills directory is configured.

    Returns
    -------
    SkillsResult
        The skill entries.

    """
    return SkillsResult(
        skills=[
            SkillEntry(
                name=d.name,
                description=_frontmatter_description(
                    (d / "SKILL.md").read_text(encoding="utf-8")
                ),
            )
            for d in _skill_dirs()
        ]
    )


@register(scope=Scope.READ)
async def get_skill(name: str, path: str = "SKILL.md") -> SkillResult:
    """
    Return one file from a skill.

    ``SKILL.md``, a ``tool_rules/*.md`` or a ``task_optimizations/*.md``
    file.

    Returns
    -------
    SkillResult
        The skill name, path and file text.

    Raises
    ------
    ToolError
        If ``name`` is not a known skill or ``path`` is not a file
        inside it.

    """
    if ".." in Path(path).parts:
        msg = f"path {path!r} must stay inside the skill directory"
        raise ToolError(msg)
    skill = next((d for d in _skill_dirs() if d.name == name), None)
    if skill is None:
        known = ", ".join(d.name for d in _skill_dirs()) or "(none)"
        msg = f"Unknown skill {name!r}; known skills: {known}"
        raise ToolError(msg)
    target = (skill / path).resolve()
    if target.parent != skill.resolve() and skill.resolve() not in target.parents:
        msg = f"path {path!r} must stay inside the skill directory"
        raise ToolError(msg)
    if not target.is_file():
        files = sorted(str(p.relative_to(skill)) for p in skill.rglob("*.md"))
        msg = (
            f"Unknown file {path!r} in skill {name!r}; known files: {', '.join(files)}"
        )
        raise ToolError(msg)
    return SkillResult(name=name, path=path, text=target.read_text(encoding="utf-8"))
