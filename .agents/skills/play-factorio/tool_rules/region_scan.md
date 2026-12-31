# `region_scan` Rules

`Scope: read.` Scan a registered region: entity counts and
target production.

Params: `name` (registered region), `surface`.

Returns: `counts` (entity-name census of the area),
`production` (`{target: 0.0}` — machine/item output,
0.0 when no machines are in the region), and the region
record. Known quirks: `targets` comes back `{}` and
`tick` is 0 even though the region was registered with
targets. Tested: copper patch area → `counts:
{"copper-ore": 100}`; spawn area → crash-site wrecks
and `character: 1`. Use `counts` as the reliable part.
