### Features

- [mcp] Add play-factorio skill
- [mod,mcp] Add register agent tool for converation executor
- [mod,mcp] minor fixes from testing
- [mod,mcp] Add command for users to make their own MCP tokens
- [mcp] Add bearer token auth to MCP
- [mod,mcp] chat context and per player toolbar settings
- [mod,mcp] Use message queue/polling for heartbeat
- [mod,mcp] add toggle to enable/disable scopes
- [mcp] hide tools for disabled scopes
- [mcp] conversation_executor prompt in the agent scope
- [mod] mod button bar button for the engineer camera
- [mod] conversation panel and agent-named chat tags
- [mod,mcp] conversation queue and /ask command
- [mcp,mod] add metrics and utility tools
- [mcp] Add HTTP support for MCP
- [mod,mcp] Add command/tool to change AI engineer's name and color
- [mod,mcp] Add status filters for observe
- [mod] plan_production operation
- [mod] attention operation
- [mod] production_stats operation
- [mod] deconstruct_entity operation

### Chores

- [mcp] Fix race condition in tests
- [mcp] Disable FastMCP banner
- [mcp] Tone down the reponse logging
- [mcp] Fix e2e leaving behind stray processes
- [mcp,mod] Rename console command from /automatron-mcp to /mcp

### Performance

- [mcp] Reuse connections for RCON
- [mcp] Rewrite the RCON bridge to be asyncio native

### Refactoring

- [mcp] Refactor MCP tools into their own modules

# Changelog

All notable changes to the MCP server are documented here. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and
this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.2] - 2026-12-26

### Changed

- The MCP container image is now built for `linux/amd64` and
  `linux/arm64` (multi-platform, via QEMU emulation), so arm64 hosts
  can pull and run it natively.

## [0.1.1] - 2026-12-26

### Fixed

- The container build is dispatched on the release tag, not `master`,
  so the `mcp-v*` image is built and pushed from the tagged commit.

## [0.1.0] - 2026-12-26

### Added

- Unit tests (`mcp/tests/`, 47 tests) for the bridge, CLI and tools, run
  by `just test mcp`.

### Changed

- Renamed from `factorio-llm-use` to `automatron-mcp`, crediting the
  original author Tsyklop (Factorio LLM Use). The distribution is
  `automatron-mcp` and the package is `automatron_mcp`.
- Linting is now strict: ruff with `ALL` rules and `ty` with every rule
  an error, both in CI.
- Requires Python 3.15 (previously 3.12).
- Removed the loopback restriction: the bridge accepts any RCON host,
  not just `127.0.0.1`, `localhost` or `::1`.
