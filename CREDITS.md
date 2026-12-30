# Credits

Automatron MCP is built from two upstream projects (Factorio LLM Use and Factorio MCP).
Both are MIT licensed. The license text is in
[LICENSE.md](https://github.com/AngellusMortis/automatron-mcp/blob/master/LICENSE.md).

## Factorio LLM Use

The original project by Tsyklop: the mod, the request protocol, the independent engineer
and the MCP server.

| Item       | Value                                          |
| ---------- | ---------------------------------------------- |
| Author     | Tsyklop                                        |
| Source     | https://github.com/Tsyklop/factorio-llm-use    |
| Mod Portal | https://mods.factorio.com/mod/factorio_llm_use |
| License    | MIT, Copyright (c) 2026 Tsyklop                |

## Factorio MCP

A fork of Factorio LLM Use 0.1.1 by Eisai, published on the Factorio Mod Portal. Its
changelog lists what it adds: the engineer camera with consented screenshots, belt and
fluid inspection, placement and pickup previews, walking progress, inventory aliases,
and the `factorio_mcp` names for the command and the remote interface.

| Item       | Value                                      |
| ---------- | ------------------------------------------ |
| Author     | Eisai (Mod Portal user `eisaiii`)          |
| Mod Portal | https://mods.factorio.com/mod/factorio_mcp |
| License    | MIT                                        |

## KillM

A fork of Factorio LLM Use by claudio_sbc, published on the Factorio Mod Portal.
It adds the autonomy controller, the in-game approval window and the Conversa
chat. The pathfinding, walk-arrival and inventory fixes, `deconstruct_entity`,
`production_stats`, `attention` and `plan_production` pulled into Automatron
MCP come from it. The chat context snapshot (0.1.35) and the `attention`
initiative reads (0.1.36) come from it too.

| Item       | Value                               |
| ---------- | ----------------------------------- |
| Author     | claudio_sbc                         |
| Mod Portal | https://mods.factorio.com/mod/killm |
| License    | MIT, Copyright (c) 2026 Tsyklop     |

## Factorio MCP Server

The metrics, control and health tools adapt ideas from Factorio MCP Server
1.0.3 by chengjiang (GPLv3): server status, UPS and memory metrics, console
commands, game speed, tick pause and an in-game self test. Every line of
Automatron MCP code was written from scratch; no upstream code, comments or
field names were copied.

| Item       | Value                                             |
| ---------- | ------------------------------------------------- |
| Author     | chengjiang                                        |
| Source     | https://github.com/du/factorio-mcp-server         |
| Mod Portal | https://mods.factorio.com/mod/factorio_mcp_server |
| License    | GPLv3                                             |

## Contributors Credited Upstream

- Antaguana: the fix that recovers the engineer after death. The 0.1.2 changelog entry
  credits it to https://github.com/Antaguana/factorio-llm-use, a fork of Factorio LLM
  Use.

## Origin of Each Part

| Path                                | Origin                                                                                                                                                                                                                 |
| ----------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `mod/factorio_mcp/`                 | Factorio MCP 0.1.5 as published on the Mod Portal: `factorio_mcp_0.1.5.zip`, SHA-1 `1b8093db2541c840dd3481ac67c7644c515360bc`                                                                                          |
| `mcp/src/factorio_llm_use/`         | The MCP server of Factorio LLM Use at commit `7a02d81af4fd354f4bf577f76703b4d3dbbecb0a`, plus the four tools of the fork in `server.py`: `inspect_flow`, `respawn_agent`, `preflight_action` and `request_camera_shot` |
| `mcp/pyproject.toml`, `mcp/uv.lock` | Factorio LLM Use at the same commit, unchanged                                                                                                                                                                         |

Both parts are snapshots of published artifacts and carry no upstream git history.

## MCP Advisor

Snapshots (`snapshot_create`, `snapshot_list`, `snapshot_diff`) and chat
(`chat_announce`, `chat_say`) are ported from MCP Advisor 0.1.0 by Seadhaler.

| Item       | Value                                     |
| ---------- | ----------------------------------------- |
| Author     | Seadhaler                                 |
| Mod Portal | https://mods.factorio.com/mod/mcp-advisor |
| License    | MIT                                       |

## Factorio MCP (Diagnostics)

Diagnostics (`inspect_power`, `inspect_threats`, `inspect_pollution`,
`inspect_defenses`, `logistic_networks`, `inspect_transport`,
`inspect_resources`, `list_trains`) are ported from Factorio MCP 0.3.0
by OLDIN_.

| Item       | Value                                      |
| ---------- | ------------------------------------------ |
| Author     | OLDIN_                                     |
| Mod Portal | https://mods.factorio.com/mod/factorio-mcp |
| Source     | https://github.com/OLDIN/factorio-mcp      |
| License    | MIT                                        |

## Orbit Factory MCP

Chemical cells (`fluid_ports`, `compile_chemical_cell`,
`test_chemical_cell`, `prepare_chemical_cell`) and regions
(`register_region`, `world_memory`, `world_overview`, `region_scan`,
`events_since`, `trace_shortage`, `compile_production_line`,
`regional_route`, `simulate_line`, `prepare_validated_line`) are ported
from Orbit Factory MCP 1.0.0.

| Item       | Value                                           |
| ---------- | ----------------------------------------------- |
| Mod Portal | https://mods.factorio.com/mod/orbit-factory-mcp |
| License    | MIT                                             |
