import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {
  loadReleases,
  parseRelease,
  promoteUnreleased,
  renderAppChangelog,
  renderIndex,
  renderOutputs,
  renderReleaseNotes,
  renderReleaseName,
} from "./lib.mjs";

// The New group repeats the headline and carries a distinct bullet.
const release = `---
version: 1.2.3
date: 2026-01-31
title: Comments everywhere
---

A short intro.

## App

### Fixes
- Chat: huge patches open without freezing the page (thanks to @someone).

### New
- Comments everywhere
- **Comments:** select text and comment on it.
`;

test("parses front matter, intro, sections, and groups", () => {
  const parsed = parseRelease(release, "changelog/1.2.3.md");
  assert.equal(parsed.version, "1.2.3");
  assert.equal(parsed.date, "2026-01-31");
  assert.equal(parsed.title, "Comments everywhere");
  assert.deepEqual(parsed.intro, ["A short intro."]);
  assert.deepEqual(parsed.app, {
    Fixes: [
      "Chat: huge patches open without freezing the page (thanks to @someone).",
    ],
    New: [
      "Comments everywhere",
      "**Comments:** select text and comment on it.",
    ],
  });
});

test("requires an App section", () => {
  assert.throws(
    () =>
      parseRelease(
        "---\nversion: 1.0.0\ndate: 2026-02-01\ntitle: T\n---\n\n## Other\n\n### New\n- x.\n",
        "f.md"
      ),
    /needs a "## App" section/
  );
});

test("rejects unknown groups and bad versions", () => {
  assert.throws(
    () => parseRelease("## App\n### Nope\n- x\n", "f.md"),
    /unknown group "Nope"/
  );
  assert.throws(
    () =>
      parseRelease(
        "---\nversion: 1.2\ndate: 2026-01-31\ntitle: T\n---\n\n## App\n",
        "f.md"
      ),
    /is not x\.y\.z/
  );
});

test("ignores unknown sections", () => {
  const parsed = parseRelease(
    "---\nversion: 1.0.0\ndate: 2026-02-01\ntitle: T\n---\n\n## App\n\n### New\n- x.\n\n## VS Code\n\n### New\n- y.\n",
    "f.md"
  );

  assert.deepEqual(parsed.app, { New: ["x."] });
});

test("renders released versions only and writes the two outputs", () => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "changelog-"));
  fs.writeFileSync(path.join(directory, "1.2.3.md"), release);
  fs.writeFileSync(
    path.join(directory, "1.2.4.md"),
    "---\nversion: 1.2.4\ndate: 2026-02-01\ntitle: Faster\n---\n\n## App\n\n### Improvements\n- Faster.\n"
  );
  fs.writeFileSync(
    path.join(directory, "unreleased.md"),
    "---\ntitle: Pending\n---\n\n## App\n\n### Fixes\n- Pending fix.\n"
  );
  const loaded = loadReleases(directory);

  const app = renderAppChangelog(loaded);
  assert.match(app, /^# Changelog\n\n/);
  assert.equal(app.includes("Legacy"), false);
  assert.equal(app.includes("Unreleased"), false);

  const notes = renderReleaseNotes(loaded.releases[1]);
  assert.equal(
    notes,
    `Comments everywhere

A short intro.

### New

- **Comments:** select text and comment on it.

### Fixes

- Chat: huge patches open without freezing the page (thanks to @someone).
`
  );
  assert.equal(notes.split("\n\n")[0], loaded.releases[1].title);
  assert.equal(notes.startsWith("#"), false);
  assert.equal(notes.includes("- Comments everywhere\n"), false);
  assert.match(notes, /- \*\*Comments:\*\* select text and comment on it\./);
  assert.equal(renderReleaseName(loaded.releases[1]), "v1.2.3");

  const index = JSON.parse(renderIndex(loaded));
  assert.equal(index.length, 2);
  assert.equal(index[0].version, "1.2.4");
  assert.equal(index[1].title, "Comments everywhere");
  assert.deepEqual(Object.keys(index[1].app), [
    "new",
    "improvements",
    "fixes",
    "misc",
  ]);
  assert.equal(Object.hasOwn(index[1], "vscode"), false);
  assert.equal(Object.hasOwn(index[1].app, "sdk"), false);

  const versionToHeadline = Object.fromEntries(
    index.map(({ version, title }) => [version, title])
  );

  assert.deepEqual(versionToHeadline, {
    "1.2.4": "Faster",
    "1.2.3": "Comments everywhere",
  });

  assert.deepEqual(Object.keys(renderOutputs(loaded)), [
    "CHANGELOG.md",
    "changelog/index.json",
  ]);
});

test("promoteUnreleased resets the template with App only", () => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "changelog-"));
  fs.writeFileSync(
    path.join(directory, "unreleased.md"),
    "---\ntitle: Something shipped\n---\n\n## App\n\n### New\n- Something shipped.\n"
  );
  const created = promoteUnreleased(directory, "2.0.0", "2026-03-01");
  assert.equal(path.basename(created), "2.0.0.md");
  assert.equal(
    fs.readFileSync(path.join(directory, "unreleased.md"), "utf8"),
    "---\ntitle:\n---\n\n## App\n"
  );
  assert.throws(
    () => promoteUnreleased(directory, "2.0.1", "2026-03-02"),
    /has no bullets/
  );
});
