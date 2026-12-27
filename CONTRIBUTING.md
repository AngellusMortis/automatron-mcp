# Contributing

Bug reports, fixes, features and docs are all welcome. Report a bug or propose a feature
in the [issue tracker](https://github.com/AngellusMortis/automatron-mcp/issues).

## Set Up

You need [uv](https://docs.astral.sh/uv/), [just](https://just.systems/) and the system
tools `shellcheck`, `actionlint` and `emmylua_check` (the Python tools come from
uv). The
Python package targets Python 3.15, pinned in `mcp/.python-version`; uv downloads it
when it is missing.

Clone the repo and install it:

```shell
git clone git@github.com:AngellusMortis/automatron-mcp.git
cd automatron-mcp
just install
```

`just install` creates `mcp/.venv` and installs the project with every dependency group.
The lint and build recipes run with `--no-sync`, so they keep the environment exactly as
this recipe synced it. Run `just install` again after pulling a dependency change.

## Develop

Run everything from the repository root. `just --list` prints every recipe.

| Recipe                 | Does                                                                                        |
| ---------------------- | ------------------------------------------------------------------------------------------- |
| `just install`         | Syncs `mcp/.venv` with the project and all dependency groups                                |
| `just lint`            | Lints and formats everything: ruff, ty, rumdl, shellcheck, yamllint, actionlint and EmmyLua |
| `just lint --check`    | Runs the same checks without modifying a file                                               |
| `just lint ruff`       | Ruff only (check with `--fix`, then format)                                                 |
| `just lint ty`         | Ty only                                                                                     |
| `just lint rumdl`      | Markdown only (rumdl)                                                                       |
| `just lint shell`      | Shellcheck only                                                                             |
| `just lint yaml`       | Yamllint only                                                                               |
| `just lint actions`    | Actionlint only                                                                             |
| `just lint lua`        | Luacheck only                                                                               |
| `just lint docs`       | Builds the docs site (zensical `--strict`) and checks its internal links                    |
| `just build`           | Builds the Python package, the mod zip and the container image                              |
| `just build mcp`       | Builds just the Python package into `mcp/dist/`                                             |
| `just build mod`       | Builds just the mod zip into `mod/dist/`                                                    |
| `just build container` | Builds just the container image                                                             |
| `just build docs`      | Builds just the production docs site into `site/`                                           |
| `just docs`            | Serves the docs site with live reload                                                       |
| `just mcp`          | Runs the MCP server from the checkout, with any options you add                             |
| `just lock`            | Recreates `mcp/uv.lock`; pass `--upgrade` to bump versions                                  |
| `just diagrams`        | Re-renders `docs/diagrams/*.mmd` to PNG                                                     |

`just lint` with no target (or `just lint all`) runs every linter.
`just lint <target> --check` reports problems without modifying anything, and `--ci`
uses the GitHub output format, as CI does. `just build` and `just build all` build all
three artifacts; `just build mcp`, `just build mod` and `just build container` build
one. Extra arguments pass through to the build being run, so
`just build mcp --sdist-only` works. `just build` needs a Docker daemon for the
container step.

CI runs each linter in its own workflow, gated on the paths it covers: `python.yml`
(build and ruff/ty), `container-mcp.yml` (MCP image build), `container-test.yml`
(test image build), `markdown.yml` (rumdl), `shell.yml` (shellcheck), `yaml.yml`
(yamllint and actionlint) and `lua.yml` (EmmyLua). The container workflows always
build, but only push when a tag is pushed.

## Python

The package is `mcp/src/automatron_mcp/`, installed as `automatron-mcp`. Ruff and ty are
configured in `mcp/pyproject.toml`: line length 88, Python 3.15 target, Ruff `ALL` rules
with NumPy docstrings, and ty with every rule an error. Python 3.15 idioms only:
`except OSError, RuntimeError:` (comma form), `str | None`, no `typing.Optional`.

The package is not published to PyPI. The `Private :: Do Not Upload` classifier in
`mcp/pyproject.toml` marks the distribution private so an accidental upload is obvious.

## Lua

The mod is the Lua at `mod/src/` plus `info.json` and `changelog.txt`. EmmyLua
(`.luarc.json` at the repo root, Lua 5.2) type-checks it against the Factorio
definitions in `mod/emmylua/`, generated on demand by `just install` / `just lint lua`
(FMTK, from the version pinned in `mod/.factorio-version`). `just lint lua` adds a
120-character line check. Run `just lint lua` before committing Lua changes.

## Docs

The docs live in `docs/`, and the root `README.md` is the mod description page.
`just lint` formats the Markdown with rumdl: one line per paragraph and per list item,
Title Case headings, `_emphasis_` and aligned tables. Run `just lint --check` to see
what CI will flag without changing files.

Diagrams are committed as `.mmd` sources in `docs/diagrams/` and rendered to PNG by
`.bin/render-diagram`, a PEP 723 script that runs under `uv run --script` with its
dependencies inlined, so no virtualenv is needed. `just diagrams` re-renders them.

## Pull Requests

A pull request needs:

- `just lint --check` passing.
- Docs in the same change, in `docs/` (or the root `README.md` for the mod description
  page).
- [Conventional Commits](https://www.conventionalcommits.org) messages: `feat:`, `fix:`,
  `docs:`, `chore:` and so on. The release tooling reads them.

## Releasing

For maintainers. The mod release is automatic, and it is currently disabled.

The
[release workflow](https://github.com/AngellusMortis/automatron-mcp/blob/master/.github/workflows/release-mod.yml)
runs [semantic-release](https://semantic-release.gitlab.io/) from `mod/src/`, where
`semantic-release-factorio` resolves `./info.json` and `./changelog.txt` from its
working directory. It reads the conventional commit history since the last tag, bumps
the version in `info.json`, rewrites `changelog.txt`, tags the release and publishes the
mod zip to the [Mod Portal](https://mods.factorio.com/mod/automatron-mcp).

It is disabled for now: `release-mod.yml` carries `paths-ignore: ["*"]` on its push
trigger, so it only runs on manual dispatch. Drop the `paths-ignore` to release on push
to `master`. It needs a `FACTORIO_TOKEN` secret in the repo settings, and the Python
package is not published to PyPI.
