# Discovery: prompts and skills as tools

Prompts (`@register(kind="prompt")`, currently only
`prompts/agent/conversation.py`) and skills
(`skill://play-factorio/...`, served by `register_skills()` via
`SkillsDirectoryProvider`) are not always exposed directly to the
agent harness. When they are not, an agent has no way to find them.
Add tools that let an agent discover both on its own.

## Rules

- One commit, `feat(...)` prefix, named permission before any commit.
- Every new operation touches every layer: `mod/src/lib/*.lua`,
  `mod/src/control.lua`, `mcp/src/automatron_mcp/tools/<group>/<module>.py`,
  `mod/test/test_*.lua` (+ `mod/test/main.lua`),
  `mcp/tests/tools/<group>/test_<module>.py`,
  `mcp/tests/integration/test_ping.py` `TOOL_COUNT`, tool counts and
  docs (`README.md`, `docs/mcp/index.md`, `docs/mcp/tools.md`,
  `docs/mod/api.md`).
- Validate with `just lint --check`, `just test mcp`, `just test mod`,
  `just test e2e --ci`, `just lint docs`.
- No upstream reference: this is original, not ported.
- **No Lua, no RCON round-trip.** Both pairs are static: they read
  the Python process only. Discovery must work with the game offline.

## Prompts

- **Python**: `tools/read/discovery.py` (or `tools/discovery/` if a
  third pair lands — keep one module until then).
  - `list_prompts` — every entry in `REGISTRY` with
    `kind="prompt"`, sorted by name: name, scope, description
    (the `Scope: …` prefixed text from `scoped_description`).
  - `get_prompt(name)` — the prompt's static text, by calling its
    registered function. Unknown name → `ToolError` listing the
    known names.
- Scope: `read` (always enabled, like the connection tools).
- `REGISTRY` is populated at import; the tools read it live, so a
  new prompt appears without touching discovery.

## Skills

- **Python**: same module.
  - `list_skills` — enumerate the `SkillsDirectoryProvider`'s
    skills (name + frontmatter `description` from each `SKILL.md`).
    When `MCP_SKILLS_DIR` is unset or missing, return an empty list
    — not an error.
  - `get_skill(name, path="SKILL.md")` — the file's text from the
    skill directory: `SKILL.md`, `tool_rules/<tool>.md`,
    `task_optimizations/<name>.md`. Unknown skill or path →
    `ToolError` listing the known skills / files. Reject `..`
    segments: `path` must stay inside the skill directory.
- Scope: `read`.
- The provider itself is not re-parsed per call: capture the skills
  directory once at `register_skills()` time (a module-level
  `_SKILLS_DIR` in `server.py`, the same way `_state.bridge` works)
  and read files from disk on each call, so edits to a skill show
  up without a restart.
- Do not re-implement skill _loading_: `get_skill` returns text,
  the agent loads it. The MCP-native `skill://` URIs keep working
  for harnesses that support them; these tools are the fallback.

## Tests

- Python: `list_prompts` returns `conversation_executor` with scope
  `agent`; `get_prompt` returns its text; unknown prompt errors.
  `list_skills` against a tmp `MCP_SKILLS_DIR` with one skill;
  unset dir → `[]`; `get_skill` reads `SKILL.md` and a
  `tool_rules/*.md` file; `../` path is rejected.
- `TOOL_COUNT` grows by 4; `test_scopes.py` / `test_auth.py` counts
  follow.

## Notes

- Not `get_capabilities` / `get_guide`: the tool list is already in
  `tools/list` (every tool's description carries its scope), and
  the `play-factorio` skill already covers usage. Discovery is
  only about prompts and skills, which `tools/list` does not show.
- Server `instructions` (a short "call `list_prompts` / `list_skills`
  first" hint on `FastMCP`) is a one-line add in `server.py` — do
  it in the same commit if `FastMCP("Automatron MCP", instructions=…)`
  accepts it, else skip; the tools are self-describing.
