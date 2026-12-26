const { readFileSync } = require("node:fs");
const { join } = require("node:path");

// Release notes come from the hand-written CHANGELOG.md, never written back.
// The [Unreleased] section is what a release publishes.
async function generateNotes() {
    const changelog = readFileSync(join(process.cwd(), "CHANGELOG.md"), "utf8");
    const unreleased = changelog.split("\n## ").find((section) =>
        section.startsWith("[Unreleased]")
    );
    if (unreleased === undefined) {
        return "";
    }
    return unreleased.replace(/^(\[Unreleased\]\s*\n)?/, "").trim();
}

module.exports = { generateNotes };
