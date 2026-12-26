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

async function analyzeCommits() {
    const release = firstRelease();
    return release === null ? null : release.version;
}

async function generateNotes() {
    const release = firstRelease();
    return release === null ? "" : release.notes;
}

module.exports = { analyzeCommits, generateNotes };
