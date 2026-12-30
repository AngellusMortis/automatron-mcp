const { execFile } = require("node:child_process");
const { promisify } = require("node:util");

const exec = promisify(execFile);

// Only commits touching one of the container's own paths count: a
// release of one container must not bump another in this monorepo.
// Scope is recorded in the notes, not used to filter: a commit that
// touches `test/factorio-test-runner` is a test-container release
// even when scoped `feat(mod)`.
// Commit type -> changelog section. Conventional Commits types map
// to their usual headers; the Factorio-specific prefixes used by
// the mod release (mod/src/.release.js) map back to the conventional
// headers so one `feat(mod,mcp)` commit lands correctly in both
// releases: info/gui/balance/graphics/sound/locale/translate are
// Features, compat is a Fix, control/other are Chores.
const SECTIONS = {
    feat: "Features",
    feature: "Features",
    info: "Features",
    gui: "Features",
    balance: "Features",
    graphics: "Features",
    sound: "Features",
    locale: "Features",
    translate: "Features",
    fix: "Bugfixes",
    compat: "Bugfixes",
    compatibility: "Bugfixes",
    perf: "Performance",
    performance: "Performance",
    chore: "Chores",
    control: "Chores",
    other: "Chores",
    docs: "Documentation",
    refactor: "Refactoring",
    style: "Style",
    test: "Tests",
    build: "Build",
    ci: "CI",
    revert: "Reverts",
};

// Minor bump: anything that adds user-facing behaviour.
const MINOR_TYPES = new Set([
    "feat",
    "feature",
    "info",
    "gui",
    "balance",
    "graphics",
    "sound",
    "locale",
    "translate",
]);
// Patch bump: fixes and performance work.
const PATCH_TYPES = new Set([
    "fix",
    "compat",
    "compatibility",
    "perf",
    "performance",
]);

function parseCommit(message) {
    const head = message.split("\n")[0];
    const match = /^(\w+)(?:\(([^)]+)\))?(!)?:\s*(.+)$/.exec(head);
    if (match === null) {
        return null;
    }
    return {
        type: match[1],
        scope: match[2] ?? null,
        subject: match[4],
        breaking: match[3] === "!" || /^BREAKING CHANGE:/m.test(message),
    };
}

async function touchedPaths(sha) {
    const { stdout } = await exec("git", [
        "diff-tree",
        "--no-commit-id",
        "--name-only",
        "-r",
        "--root",
        sha,
    ]);
    return stdout.split("\n").filter(Boolean);
}

async function releaseCommits(lastRelease, { paths }) {
    const range = lastRelease?.gitTag ? `${lastRelease.gitTag}..HEAD` : "HEAD";
    const { stdout } = await exec("git", [
        "log",
        range,
        "--format=%H%x00%B%x1e",
    ]);
    const commits = [];
    for (const record of stdout.split("\x1e")) {
        const [sha, ...rest] = record.trimStart().split("\x00");
        const message = rest.join("\x00").trim();
        if (!sha || !message) {
            continue;
        }
        const parsed = parseCommit(message);
        if (parsed === null) {
            continue;
        }
        const touched = await touchedPaths(sha);
        if (
            !touched.some((path) =>
                paths.some((prefix) => path.startsWith(prefix)),
            )
        ) {
            continue;
        }
        commits.push(parsed);
    }
    return commits;
}

async function analyzeCommits(pluginConfig, { lastRelease }) {
    const commits = await releaseCommits(lastRelease, pluginConfig);
    if (commits.some((commit) => commit.breaking)) {
        return "major";
    }
    if (commits.some((commit) => MINOR_TYPES.has(commit.type))) {
        return "minor";
    }
    if (commits.some((commit) => PATCH_TYPES.has(commit.type))) {
        return "patch";
    }
    if (commits.some((commit) => commit.type in SECTIONS)) {
        return "patch";
    }
    return null;
}

async function generateNotes(pluginConfig, { lastRelease, nextRelease }) {
    const commits = await releaseCommits(lastRelease, pluginConfig);
    const grouped = new Map();
    for (const commit of commits) {
        const section = SECTIONS[commit.type];
        if (section === undefined) {
            continue;
        }
        if (!grouped.has(section)) {
            grouped.set(section, []);
        }
        grouped
            .get(section)
            .push(
                `${commit.scope ? `[${commit.scope}] ` : ""}${commit.subject}`,
            );
    }
    if (grouped.size === 0) {
        return "";
    }
    const lines = [];
    for (const [section, items] of grouped) {
        lines.push(`### ${section}`, "");
        for (const item of items) {
            lines.push(`- ${item}`);
        }
        lines.push("");
    }
    return lines.join("\n").trimEnd();
}

module.exports = { analyzeCommits, generateNotes };
