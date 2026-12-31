# Advanced tools — not ready yet

These tools come from other projects, are not fully
fleshed out, and need knowledge this skill does not yet
teach. **Do not use them.** Fill them in during a
playthrough, one at a time, once a task needs them.

- Blueprint pipeline: `blueprint_catalog`, `export_blueprint`,
  `inspect_blueprint`, `capture_blueprint`,
  `import_blueprint`, `create_plan`, `apply_plan`,
  `inspect_plan`, `preview_plan`, `find_sites`,
  `make_blueprint`, `prepare_blueprint`, `deploy_ghosts`,
  `inspect_job`, `factory_history`.
- Production-line pipeline: `compile_production_line`,
  `simulate_line`, `prepare_validated_line`.
- Chemical-cell pipeline: `compile_chemical_cell`,
  `test_chemical_cell`, `prepare_chemical_cell`.

Probed shapes (do not rely on them): `compile_production_line
{recipe: "iron-plate"}` → `id: 1, line_id: 0, ok: false`;
`compile_chemical_cell` → `cell_id: 0, ready: false`;
`make_blueprint` → `state: "ready", ref: ""`. What
makes `ok`/`ready` true, and what `ref` is for, is
unknown.
