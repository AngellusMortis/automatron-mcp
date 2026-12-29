# `research` Rules

Read research and available technologies; optionally queue one
normally. Do not use it to cheat research — queue only through
this tool, with a real lab and prerequisites.

Params: `force` (default player), `start` (technology name, or
omit to read only).

Returns: `current`, `progress`, `available[]`.

Tested: read returned `available: [electronics, steam-power]`,
no current research. Starting `steam-power` with no lab failed:
"Research could not be queued" — build a lab and meet
prerequisites first.
