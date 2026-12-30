### Features

- [mod] conversation panel and agent-named chat tags
- [mcp] Add HTTP support for MCP

### Performance

- [mcp] Reuse connections for RCON

# Changelog

## 0.1.1

### Fixed

- `factorio-test-runner` creates `/factorio/mods` before linking mods in
  `server` mode, so a fresh container no longer fails on the first
  symlink.

### Changed

- The test container image is now built for `linux/amd64` and
  `linux/arm64` (multi-platform, via QEMU emulation), so arm64 hosts
  can pull and run it natively.

## 0.1.0

### Added

- FactorioTest container (`Dockerfile`) on `factoriotools/factorio:2.1.28`:
  the Factorio headless server and `factorio-test-cli`, with mods mounted
  under `/mods`.
- `factorio-test-runner` entrypoint: runs FactorioTest headless, or a
  headless server with RCON opt-in (`RCON=true`), returning the result as
  the container's exit code.
