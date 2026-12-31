# `fluid_ports` Rules

`Scope: read.` A recipe's fluid inputs and outputs and a
machine's ports.

Params: `machine`, `recipe` (required, internal names).

Returns: `inputs` / `outputs` (`name`, `amount`),
`connections`, `category`. Tested: `chemical-plant` /
`sulfuric-acid` → water 100 in, sulfuric-acid 50 out;
a non-fluid recipe (`iron-plate` in `stone-furnace`)
returns empty inputs/outputs and `category: "none"`.
