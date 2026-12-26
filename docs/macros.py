"""Jinja macros for the docs pages, loaded by zensical.extensions.macros."""

import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
CHANGELOG = REPO / "mod" / "src" / "changelog.txt"
INFO = REPO / "mod" / "src" / "info.json"

# the Factorio changelog is one entry per version: a 99-dash separator, a
# Version: line, a Date: line, then indented section headings and bullets
SEPARATOR = re.compile(r"^-{99}$")
SECTION = re.compile(r"^  ([A-Z][A-Za-z ]*):$")
ITEM = re.compile(r"^    - (.*)$")


def _changelog_entries() -> list[dict[str, object]]:
    """Parse `mod/src/changelog.txt` into entries, newest first."""
    entries: list[dict[str, object]] = []
    current: dict[str, object] | None = None
    section: dict[str, str] | None = None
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
            current["sections"].append(section)  # type: ignore[attr-defined]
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
        for section in entry["sections"]:  # type: ignore[attr-defined]
            lines.append(f"### {section['name']}")
            lines.append("")
            for item in section["items"]:
                lines.append(f"- {item}")
            lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def define_env(env) -> None:
    """Expose the mod version and the changelog macro to docs pages."""
    info = json.loads(INFO.read_text(encoding="utf-8"))
    env.variables["mod_version"] = info["version"]
    env.variables["mod_name"] = info["name"]
    env.variables["mod_title"] = info["title"]

    @env.macro
    def changelog() -> str:
        """Render `mod/src/changelog.txt` as Markdown.

        Returns
        -------
        str
            One `##` heading per version, with a `###` heading per section
            and a bullet per change.
        """
        return _changelog_markdown()
