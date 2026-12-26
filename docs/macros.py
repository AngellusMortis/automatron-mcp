"""Jinja macros for the docs pages, loaded by zensical.extensions.macros."""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import TYPE_CHECKING, Any, NotRequired, Protocol, TypedDict

if TYPE_CHECKING:
    from collections.abc import Callable

REPO = Path(__file__).resolve().parent.parent
CHANGELOG = REPO / "mod" / "src" / "changelog.txt"
INFO = REPO / "mod" / "src" / "info.json"

# the Factorio changelog is one entry per version: a 99-dash separator, a
# Version: line, a Date: line, then indented section headings and bullets
SEPARATOR = re.compile(r"^-{99}$")
SECTION = re.compile(r"^  ([A-Z][A-Za-z ]*):$")
ITEM = re.compile(r"^    - (.*)$")


class _Entry(TypedDict):
    """One parsed changelog version."""

    version: str
    sections: list[_Section]
    date: NotRequired[str]


class _Section(TypedDict):
    """One changelog section (e.g. Features, Bugfixes)."""

    name: str
    items: list[str]


class _MacroEnv(Protocol):
    """The zensical macros environment passed to `define_env`."""

    variables: dict[str, Any]

    def macro(self, func: Callable[..., Any]) -> Callable[..., Any]:
        """Register a Jinja macro."""
        ...


def _changelog_entries() -> list[_Entry]:
    """Parse `mod/src/changelog.txt` into entries, newest first."""
    entries: list[_Entry] = []
    current: _Entry | None = None
    section: _Section | None = None
    for line in CHANGELOG.read_text(encoding="utf-8").splitlines():
        if SEPARATOR.match(line):
            continue
        if line.startswith("Version: "):
            current = {
                "version": line.removeprefix("Version: ").strip(),
                "sections": [],
            }
            entries.append(current)
            section = None
            continue
        if line.startswith("Date: "):
            if current is not None:
                current["date"] = line.removeprefix("Date: ").strip()
            continue
        match = SECTION.match(line)
        if match and current is not None:
            section = {"name": match.group(1), "items": []}
            current["sections"].append(section)
            continue
        match = ITEM.match(line)
        if match and section is not None:
            section["items"].append(match.group(1))
    return entries


def _changelog_markdown() -> str:
    """Render the parsed entries as Markdown, newest first."""
    lines: list[str] = []
    for entry in _changelog_entries():
        lines.append(f"## {entry['version']} — {entry.get('date', '')}")
        lines.append("")
        for section in entry["sections"]:
            lines.append(f"### {section['name']}")
            lines.append("")
            lines.extend(f"- {item}" for item in section["items"])
            lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def define_env(env: _MacroEnv) -> None:
    """Expose the mod version and the changelog macro to docs pages."""
    info = json.loads(INFO.read_text(encoding="utf-8"))
    env.variables["mod_version"] = info["version"]
    env.variables["mod_name"] = info["name"]
    env.variables["mod_title"] = info["title"]

    @env.macro
    def changelog() -> str:
        """
        Render `mod/src/changelog.txt` as Markdown.

        Returns
        -------
        str
            One `##` heading per version, with a `###` heading per section
            and a bullet per change.

        """
        return _changelog_markdown()
