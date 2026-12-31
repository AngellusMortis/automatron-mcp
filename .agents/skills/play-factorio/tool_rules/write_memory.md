# `write_memory` Rules

`Scope: write.` Write one entry in the world memory
key/value store.

Params: `key`, `value` (string or number).

Returns: `key`, `value`, and the current `memory`.
Tested: `write_memory {key: "probe", value: "hello"}`
then `read_memory` showed it. World memory is mod
storage, not the skill's files — keep `name_mapping.md`
in the workspace until a playthrough proves a use for
this store.
