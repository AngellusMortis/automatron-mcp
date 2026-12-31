# `read_memory` Rules

`Scope: read.` Read the world memory key/value store.

Params: `key` (optional). With no key, return the whole
store; with a key, read one entry.

Returns: `memory` (whole store), `key`, `value`. Tested:
after `write_memory {key: "probe", value: "hello"}`,
`read_memory {key: "probe"}` → `value: "hello"`, and a
no-key call returned `memory: {probe: "hello"}`.
