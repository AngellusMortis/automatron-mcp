# Test Harness

A standalone FactorioTest container. It contains only Factorio, Node,
`factorio-test-cli`, and the `factorio-test` mod — the mod under test is
mounted in at runtime, so the image is built once and reused for every
mod.

## What It Is

- `Dockerfile` — `factoriotools/factorio:2.1.28`, Node 24.24.0,
  `factorio-test-cli@3.9.0`, and the `factorio-test` mod 3.2.0 built
  from source (the mod portal download needs account credentials, and
  the CLI only reuses a mod it finds as a directory).
- `factorio-test-runner` — the entrypoint. `test` runs FactorioTest
  headless against a mod and returns its exit code; `server` runs a
  headless server with RCON opt-in; `shell` drops into bash.
- `CHANGELOG.md`, `.releaserc`, `mcp/.release.js` — semantic-release
  generates the changelog from commits and drives the `test-v*`
  release.

Nothing else is baked in. The mod under test (and any dependency zips
or directories) is mounted under `/mods` at runtime.

## Running Tests

Build the image:

```sh
docker build -f Dockerfile -t factorio-test:local .
```

Run it against a mod (and any dependency mods), mounted under `/mods`:

```sh
docker run --rm \
    -v ./my-mod:/mods/my-mod \
    -v ./dependency.zip:/mods/dependency.zip \
    factorio-test:local test
```

The container exits 0 when the tests pass, 1 when they fail. If several
mods are mounted, the first entry in `/mods` is the mod under test;
pass a path explicitly to pick another:

```sh
docker run --rm \
    -v ./my-mod:/mods/my-mod \
    -v ./other-mod:/mods/other-mod \
    factorio-test:local test /mods/other-mod
```

## Running a Server

```sh
docker run -d --name factorio-test-server \
    -v ./my-mod:/mods/my-mod \
    -e RCON=true \
    -p 27015:27015 -p 34197:34197/udp \
    factorio-test:local server
```

This generates a save and serves it with RCON on 27015 (password
`test-password`, in `/factorio/config/rconpw`) and the game port on
34197/udp. The save defaults to `factorio-test` and the server name
defaults to the save name; set `SAVE_NAME` and `SERVER_NAME` to change
them. Stop it with `docker rm -f factorio-test-server`.

## Docker Compose

The same thing, as a compose file:

```yaml
services:
    test:
        build:
            context: .
            dockerfile: Dockerfile
        image: factorio-test:local
        volumes:
            - ./my-mod:/mods/my-mod
            - ./dependency.zip:/mods/dependency.zip

    server:
        build:
            context: .
            dockerfile: Dockerfile
        image: factorio-test:local
        volumes:
            - ./my-mod:/mods/my-mod
        command: ["server"]
        environment:
            RCON: "true"
            SAVE_NAME: "factorio-test"
            SERVER_NAME: "factorio-test"
        ports:
            - "27015:27015"
            - "34197:34197/udp"
```

Then:

```sh
docker compose run --rm test test
docker compose up -d server
```

## Releasing

`test-v<version>` is the tag prefix; `release-container.yml` (dispatch
with `container: test`) runs semantic-release from this directory and
dispatches `container-test.yml`, which builds the image to
`ghcr.io/angellusmortis/factorio-test`.
