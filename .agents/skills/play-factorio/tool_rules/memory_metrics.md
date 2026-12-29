# `memory_metrics` Rules

`Scope: read.` Read connected players, surface chunk counts
and research queues. No params.

Returns: `connected_players`, `surfaces[]` (`name`,
`loaded_chunks`), `forces[]` (`name`,
`research_queue_length`), `host_rss_bytes`.

Tested: 1 player, `nauvis` `loaded_chunks: null`, all forces
queue length 0, `host_rss_bytes: 112361472`. `loaded_chunks`
may be null — do not treat null as 0 chunks.
