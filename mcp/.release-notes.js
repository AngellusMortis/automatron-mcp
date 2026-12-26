const { readFileSync } = require("node:fs");
const { join } = require("node:path");

// The hand-written CHANGELOG.md is the release manifest, never written
// back: the first "## [x.y.z]" heading is the next release and its body
// is the release notes. Commits are never consulted.
function firstRelease() {
    const changelog = readFileSync(join(process.cwd(), "CHANGELOG.md"), "utf8");
    const section = changelog
        .split("\n## ")
        .find((part) => /^\[\d+\.\d+\.\d+\]/.test(part));
    if (section === undefined) {
        return null;
    }
    const [heading, ...body] = section.split("\n");
    return {
        version: heading.match(/^\[(\d+\.\d+\.\d+)\]/)[1],
        notes: body.join("\n").trim(),
    };
}

async function analyzeCommits(_, { lastRelease }) {
    const release = firstRelease();
    if (release === null) {
        return null;
    }
    const current = lastRelease?.version ?? "0.0.0";
    const [major, minor, patch] = release.version.split(".").map(Number);
    const [cMajor, cMinor, cPatch] = current.split(".").map(Number);
    if (major !== cMajor) {
        return "major";
    }
    if (minor !== cMinor) {
        return "minor";
    }
    if (patch !== cPatch) {
        return "patch";
    }
    return null;
}

async function generateNotes() {
    const release = firstRelease();
    return release === null ? "" : release.notes;
}

// semantic-release computes the next version from the last tag, so set
// the changelog version and its tag here, before the tag is created.
async function prepare(options, { nextRelease }) {
    const release = firstRelease();
    if (release === null) {
        return;
    }
    nextRelease.version = release.version;
    nextRelease.gitTag = options.tagFormat.replace("${version}", release.version);
    nextRelease.name = nextRelease.gitTag;
}

module.exports = { analyzeCommits, generateNotes, prepare };
