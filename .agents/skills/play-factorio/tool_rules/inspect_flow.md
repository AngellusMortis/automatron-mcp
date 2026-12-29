# `inspect_flow` Rules

Inspect one entity's belt lanes, fluid-port connections and
underground-belt partner.

Params: `name` + `position` (or `unit_number`), `surface`.

Returns: `transport` (supported, total, lines), `fluids`
(supported, total, storages), `underground` (supported, type,
paired, partner), plus the entity record.

Tested on a spaceship: `transport: {supported: false}`,
`fluids: {supported: true, total: 0}`, `underground:
{supported: false}`. Use only on belts, pipes and underground
belts — a container gives you the `supported: false` shape.
