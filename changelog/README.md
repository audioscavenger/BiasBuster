# Release notes source

One file per release, plus `unreleased.md` for what has not shipped. At release time `npm run release` turns `unreleased.md` into `<version>.md` with today's date and renders `CHANGELOG.md` and `changelog/index.json` from the released files. Edit the files here; the generated ones are overwritten and hold released versions only, so editing `unreleased.md` never leaves them stale.

```markdown
---
version: 1.2.3
date: 2026-01-31
title: One-line headline, two to six words
---

Optional intro paragraph shown above the groups.

## App

### New

- Something the user could not do before.

### Improvements

- Something they could do works better now.

### Fixes

- Something was broken; name the symptom.

### Misc

- Bundled tool versions, packaging, platform support, retirements.
```

Groups may appear in any order in a source file; the generator emits them as New, Improvements, Fixes, Misc and drops empty ones. Every release needs a `title`; `unreleased.md` carries only the `title` line in its front matter and gets `version` and `date` at release time.

How to write the title and the bullets lives in `skills/update-changelog/SKILL.md`.
