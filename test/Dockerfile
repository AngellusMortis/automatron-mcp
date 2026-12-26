# syntax=docker/dockerfile:1
FROM factoriotools/factorio:2.1.28 AS test

ARG NODE_VERSION=24
ARG FACTORIO_TEST_CLI_VERSION=3.9.0
ARG FACTORIO_TEST_VERSION=3.2.0
ARG FACTORIO_TEST_COMMIT=5696d37d6a48cfb4966e70836140e1eab5916711

RUN --mount=type=cache,id=apt-test,target=/var/cache/apt,sharing=locked \
    apt-get update -qq && apt-get install -yqq --no-install-recommends \
    ca-certificates gnupg jq unzip \
    && curl -fsSL "https://deb.nodesource.com/setup_${NODE_VERSION}.x" \
        | bash - \
    && apt-get install -yqq --no-install-recommends nodejs=24.24.0-1nodesource1

RUN --mount=type=cache,id=npm-test,target=/root/.npm \
    npm install --global "factorio-test-cli@${FACTORIO_TEST_CLI_VERSION}"

# the CLI reuses a directory mod as-is, so no portal download
RUN --mount=type=cache,id=npm-test,target=/root/.npm \
    mkdir -p /opt/factorio-test \
    && curl -fsSL -o /tmp/factorio-test.tar.gz \
        "https://github.com/GlassBricks/FactorioTest/archive/${FACTORIO_TEST_COMMIT}.tar.gz" \
    && mkdir -p /tmp/factorio-test-src \
    && tar -xzf /tmp/factorio-test.tar.gz -C /tmp/factorio-test-src --strip-components=1 \
    && mkdir -p /tmp/factorio-test-src/luassert/luassert /tmp/factorio-test-src/luassert/say \
    && curl -fsSL -o /tmp/luassert.tar.gz \
        https://github.com/GlassBricks/luassert-factorio/archive/13eaf0f812ba478b995e427a7cb179977ee72ac8.tar.gz \
    && tar -xzf /tmp/luassert.tar.gz -C /tmp/factorio-test-src/luassert/luassert --strip-components=1 \
    && curl -fsSL -o /tmp/say.tar.gz \
        https://github.com/Olivine-Labs/say/archive/3e1f783d0aa496eb21d16e85b2235335cb9332df.tar.gz \
    && tar -xzf /tmp/say.tar.gz -C /tmp/factorio-test-src/luassert/say --strip-components=1 \
    && cd /tmp/factorio-test-src \
    && npm ci --ignore-scripts --no-audit --no-fund \
    && mkdir -p /tmp/factorio-test-out \
    && npm run build -w mod \
    && cd mod \
    && npx fmtk package --outdir /tmp/factorio-test-out \
    && unzip -q "/tmp/factorio-test-out/factorio-test_${FACTORIO_TEST_VERSION}.zip" \
        -d /opt/factorio-test \
    && rm -rf /tmp/factorio-test.tar.gz /tmp/luassert.tar.gz /tmp/say.tar.gz \
        /tmp/factorio-test-src /tmp/factorio-test-out \
    && chmod -R a+rX /opt/factorio-test

RUN mkdir -p /factorio/config \
    && echo "test-password" > /factorio/config/rconpw \
    && chown factorio:factorio /factorio/config/rconpw

COPY factorio-test-runner /usr/local/bin/factorio-test-runner
RUN chmod +x /usr/local/bin/factorio-test-runner

ENTRYPOINT ["/usr/local/bin/factorio-test-runner"]
