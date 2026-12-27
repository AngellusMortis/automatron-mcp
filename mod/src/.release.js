const { execFile } = require("node:child_process");
const { promisify } = require("node:util");

const exec = promisify(execFile);

// Only commits touching the mod itself count: mcp/, test/ and docs commits
// must not bump the mod version in this monorepo.
const MOD_PREFIX = "mod/src/";

const SECTIONS = {
    info: "Info",
    feat: "Features",
    feature: "Features",
    gui: "Gui",
    balance: "Balancing",
    perf: "Optimizations",
    performance: "Optimizations",
    compat: "Compatibility",
    compatibility: "Compatibility",
    fix: "Bugfixes",
    graphics: "Graphics",
    sound: "Sounds",
    locale: "Locale",
    translate: "Translation",
    control: "Control",
    other: "Changes",
};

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

async function touchesMod(sha) {
    const { stdout } = await exec("git", [
        "diff-tree",
        "--no-commit-id",
        "--name-only",
        "-r",
        "--root",
        sha,
    ]);
    return stdout.split("\n").some((path) => path.startsWith(MOD_PREFIX));
}

async function modCommits(lastRelease) {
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
        if (parsed !== null && (await touchesMod(sha))) {
            commits.push(parsed);
        }
    }
    return commits;
}

async function analyzeCommits(_, { lastRelease }) {
    const commits = await modCommits(lastRelease);
    if (commits.some((commit) => commit.breaking)) {
        return "major";
    }
    if (commits.some((commit) => commit.type === "feat" || commit.type === "feature")) {
        return "minor";
    }
    if (commits.some((commit) => commit.type in SECTIONS)) {
        return "patch";
    }
    return null;
}

async function generateNotes(_, { lastRelease, nextRelease }) {
    const commits = await modCommits(lastRelease);
    const grouped = new Map();
    for (const commit of commits) {
        const section = SECTIONS[commit.type];
        if (section === undefined) {
            continue;
        }
        if (!grouped.has(section)) {
            grouped.set(section, []);
        }
        grouped.get(section).push(
            `${commit.scope ? `[${commit.scope}] ` : ""}${commit.subject}`,
        );
    }
    if (grouped.size === 0) {
        return "";
    }
    const lines = [
        "---------------------------------------------------------------------------------------------------",
        `Version: ${nextRelease.version}`,
        `Date: ${new Date().toISOString().slice(0, 10)}`,
    ];
    for (const [section, items] of grouped) {
        lines.push(`  ${section}:`);
        for (const item of items) {
            lines.push(`    - ${item}`);
        }
    }
    return lines.join("\n");
}

module.exports = { analyzeCommits, generateNotes };
