# ASCII vision snapshot

A text map for the LLM: a bounded grid of glyphs around a
position, with fog-of-war cells, so the agent can see terrain
and structures without a camera. The camera panel is for
humans; this is for the agent.

Source: Second Shift 0.1.7 `vision.lua:13-78` (24/48/96-tile
grid, `.`/`?`/`w`/`i`/`c` glyphs, 64-tile bound) and Pi
Companion `map` renderer (rail/signal glyphs, downsampled).
See `~/private/automatron-mcp/analysis/second-shift.md` and
`~/private/automatron-mcp/analysis/factorio-pi.md`.

## Rules

- Read-only: a read tool, no save mutation.
- Bounded: default 48 tiles, max 96. A full-surface map is
  never returned — the agent zooms in, it does not dump.
- Fog of war is data, not decoration: an uncharted chunk is
  `?`, never a guess. The agent must know what it has not seen.
- Glyphs are stable across calls: same tile, same glyph, so
  two snapshots diff cleanly.

## Current state (do not rewrite from scratch)

- `observe` (`mod/src/tools/read/world.lua`) returns entity
  records in engine order, not a spatial grid.
- `attention` (`mod/src/tools/read/attention.lua`) reports
  buildable ghosts behind `initiative`, not terrain.
- `lib/world.lua` already iterates chunks and tiles; reuse
  its helpers, do not reimplement chunk iteration.
- No `vision` operation exists yet.

## 1. `vision` operation (mod)

New `mod/src/lib/vision.lua`, registered in
`mod/src/tools/read/vision.lua` as `vision`:

- Parameters: `x`, `y` (centre), `size` (tiles, default 48,
  clamped to 96), `surface` (default the agent's).
- Grid: rows north-to-south, columns west-to-east, one glyph
  per tile.
- Glyphs, in priority order (first match wins):
  - `?` — chunk not charted (`force.is_chunk_visible` (as `lib/camera.lua:98` uses)).
  - `w` — water tile.
  - `i` — inserter.
  - `c` — chest.
  - `r` — rail (any rail entity).
  - `S` — signal.
  - `B` — belt.
  - `M` — assembling machine.
  - `D` — mining drill.
  - `T` — tree.
  - `.` — empty land.
  - `E` — enemy entity.
  - `G` — ghost.
- A tile with an entity reports the entity glyph; terrain
  only when no entity is present. Entities are read with
  `find_entities_filtered({area = ...})` once, not per tile.
- Return `{size, center = {x, y}, rows = {…}}` — rows as
  strings, not per-tile tables (the LLM reads text, not JSON).

## 2. Python tool

`mcp/src/automatron_mcp/tools/read/vision.py`: `vision(x, y,
size=None, surface=None)` returning `VisionResult`
(`size`, `center`, `rows: list[str]`). Register in
`tools/read/__init__.py`. `TOOL_COUNT` in
`mcp/tests/integration/test_ping.py` +1.

## Tests

- Mod (`mod/test/test_vision.lua`): a known layout (belt,
  chest, water, tree, ghost, uncharted chunk) renders the
  expected glyphs; `size` clamps at 96; an uncharted chunk
  is `?` even where an entity exists.
- Python (`mcp/tests/tools/read/test_vision.py`): rows
  round-trip through `VisionResult`.

## Order

1. `lib/vision.lua` + `tools/read/vision.lua`.
2. Python tool + types.
3. Tests.
4. Docs: `docs/mcp/tools.md`, `docs/mod/api.md`, `README.md`
