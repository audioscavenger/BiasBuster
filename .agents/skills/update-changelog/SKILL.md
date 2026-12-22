---
name: update-changelog
description: Write changelog notes or cut a Gitea Release when the maintainer asks.
license: MIT
compatibility: opencode
disable-model-invocation: true
---

## Gate

Pick one branch from the current message. This table is the whole gate:

| Message asks for                                  | Branch            |
| ------------------------------------------------- | ----------------- |
| Update the changelog, draft notes, or write notes | Write-only branch |
| `bump X and ship`                                 | Release branch    |
| `push and release`, `release and push`            | Release branch    |
| `push and ship`                                   | Release branch    |

Anything outside the table gets no file changes, no commit, no tag, and no Release. Report that the request is outside the table and stop.

## Write-only branch

Write `changelog/unreleased.md` and nothing else. Never run `dev.mjs create-release` or edit what it generates; `changelog/README.md` has the format. `npm run changelog:check` validates and writes nothing.

## Release branch

One branch covers promote, check, bump, sync, commit, tag, and the confirmed push of `main` and the tag. Run those steps in that order and stop on a failure. In this branch, "release" on its own means the same complete sequence.

1. Resolve the version. `bump X and ship` names version X. The other release phrases omit a version, so the omitted version defaults to the count of non-merge commits since the last `v*` tag added to that tag's patch number. Last tag `v1.6.4` plus 5 non-merge commits gives computed default `1.6.9`. An explicit `--version` overrides that default for a minor, major, or corrective release. A named version must be at least the computed default and greater than the current `package.json` version. A named version lower than the computed default, equal to or backward from the current version, or malformed is rejected. Report both the named version and the computed default, then stop. When a request names two versions, reject it unless they match; report both named versions and stop. With no named version, if the computed default is not greater than the current `package.json` version, stop and ask for an explicit `--version`. Git history is the version ledger; no separate counter file exists.
2. Promote, check, bump, and sync: `npm run release -- --version <version>` promotes `changelog/unreleased.md`, runs `npm run check`, bumps `package.json`, and syncs the plugin manifest.
3. Commit: `git add package.json .claude-plugin/plugin.json CHANGELOG.md changelog/`, then `git commit -m "release v<version>"`.
4. Tag: `git tag v<version>`.
5. Push: ask for confirmation before pushing. The commit and tag stay local until the maintainer confirms. Name the exact tag `v<version>` and say that the push publishes the Gitea Release. Do not push before the maintainer confirms. After confirmation, push `main` and the tag together with `git push origin main v<version>`. The confirmed push is `main` plus the tag; a tag-only push happens only when the maintainer explicitly says tag-only. Then publish the release via Gitea MCP `release_write`. Then clean up: delete the merged local branches and remove the worktrees this work created. Delete nothing that holds unmerged work, uncommitted changes, or a branch checked out elsewhere; report those instead.

The release flow creates no public Release before the push; after the push, publish via Gitea MCP `release_write`.

`unreleased.md` opens with a `title:` front matter line (see The title) and holds two sections:

- `## App` - This repo.

## The shape of a release

Each section (`## App`) is grouped; list only non-empty groups:

```markdown
### New

- Project actions in worktrees: a session in a worktree can use the parent project's saved actions.

### Improvements

- Docs: clearer installation instructions for the changelog package.

### Fixes

- Links: broken relative links in AGENTS.md.

### Misc

- Tooling: updated lint and format gates.
```

Where a change goes:

- **New** - something the user could not do before: a feature, a surface, a language.
- **Improvements** - something they could do works better or reads clearer now.
- **Fixes** - something was broken and showed a wrong result; the bullet names the symptom.
- **Misc** - bundled tool versions, packaging, platform support, retirements. Rarely more than a few lines.

The maintainer's calls on the borderline cases:

- A rework of something that already existed (multi-run moved into the composer) is an **Improvement**, however large.
- Something that made the app hang or stutter (tooltips or menus jolting the whole window) is a **Fix**, named by that symptom.
- Minor polish (a dialog laid out in two columns, quieter metadata text) gets no bullet at all.

The generator orders the groups and drops empty ones; version and date are its concern.

## The title

Every release carries a one-line `title:` in its front matter. The website lists it beside the version and uses it as the heading of the release page, so it is the one line most people read. It answers "what would a user remember this release for":

- **Two to six words** naming the change most users will notice. For a fix-only patch, name what works again: `Terminal works again on Windows`, `Faster session switching`.
- **Plain words, sentence case**; product names keep their casing. No area prefix with a colon, no trailing period, no version number, no credit.
- **Never a category alone** (`Fixes`, `Stability`, `Improvements`, `Polish`) and **never a bare area** (`Git`, `Frontend`): the title has to teach the reader something.
- Two headliners at most, joined with `and`, and only when the release really has two.
- **A small joke that still names the change** is the tradition: `Warm sessions, cold diffs`, `Tea time for git`, `Our monthly sidebar redesign`. Self-irony about our own habits lands best. Offer the maintainer a few, with a recommendation.

In `unreleased.md` it sits at the top:

```markdown
---
title: Comments on code in Frontend
---

## App
```

## The bullet

The reader is a user of the app. They never opened the code, they will not open the PR, and they give a bullet about five seconds. Write for that reader:

- **One sentence, two at most.** A bold highlight may take three. Under about 200 characters for a regular bullet.
- **Name what they see or do.** The screen, the button, the gesture, the outcome. When a fix removed a symptom, name the symptom in plain words ("froze the page", "sent the comment by accident", "stopped at the first page").
- **Plain words only.** Anything a user would have to look up is out: store, cache, route, payload, reconcile, authoritative, lifecycle, runtime, listing, revision, PTY, bridge. Internal component names are out unless the user sees them on screen.
- **Area prefix, then the fact.** `Settings/Providers:`, `Git:`, `Frontend:`, `Server:`, `CLI:` in the main file. A highlight bolds its prefix: `- **Project actions:** ...`.
- **Details stay in the PR.** No commit hashes, file paths, numbers that do not change what the user does, or mechanism. One concrete number is fine when it is the whole point ("more than 200 sessions").

Worked example, same change:

> Weak: _a saved action counts as running exactly while its command runs. When the command exits, the stop icon goes away even if the terminal tab stays open, and a second client can start the action again. Every client shows the same run, and the sidebar marks a directory that has one. Sessions in a linked worktree can use the parent project's actions; they run in the worktree by default._
>
> Good: _the running state of a saved action is reliable now. It shows as running only while the command is really running, every device sees the same state, and the sidebar shows which project has something running. Worktrees can use the parent project's actions._

The weak version is accurate and lost the reader at the first comma. The good version keeps the three things a user notices and drops the mechanics that explain them.

Load `skills/communication-style/SKILL.md` and run its pattern scan over the finished sections; its rules on em dashes, hedging, and puffery apply here unchanged.

## Gather

Determine the base and read everything through `HEAD`:

```bash
BASE=$(git describe --tags --match 'v*' --abbrev=0 2>/dev/null || git rev-list --max-parents=0 HEAD)
git log --oneline "$BASE"..HEAD
git diff --stat "$BASE"..HEAD
```

A hotfix ships from a `release/X.Y` branch, so its tag is not in `main`'s history and `BASE` stays at the release before it. Its changes already reached users: leave out every commit a hotfix since `BASE` cherry-picked. The hotfix tags are the `v*` tags newer than `BASE` that are not ancestors of `HEAD`, and each picked commit carries a `(cherry picked from commit <sha>)` line:

```bash
for tag in $(git tag --list 'v*' --no-merged HEAD); do
  git log --format=%B "$BASE".."$tag" | grep -oE 'cherry picked from commit [0-9a-f]+' | awk '{print $NF}'
done
```

On a release branch, writing a hotfix's own notes, the range is `BASE..HEAD` of that branch: only the picked changes.

**Follow-ups fold in.** A maintainer commit that completes or reworks a merged PR (a "complete ... follow-ups" commit, a reshaping merge) has no bullet of its own; its user-visible effect goes into the bullet of the PR it finished, written as one behaviour. Changes that affect neither app users nor extension authors (tooling, CI, tests, docs, dead-code removal, internal guards) get no bullet.

Gathering is complete when every user-visible change has evidence, a known platform reach, and a contributor identity where one exists.

## Order and highlights

- Inside each group, sort by user impact: breaking changes, then what most users meet daily, then the rest, visual polish last.
- Bold the prefix of the strongest one to three bullets in the whole release and put each at the top of its group. A highlight introduces a capability, changes a common workflow, or fixes something severe. Size of the diff and effort spent are not reasons to bold.
- A change that is both a feature and a fix (a reworked area) gets one bullet in the group that describes what the user gains most; a second bullet only when the two halves are things a user would look for separately.
- Rank each changelog on its own; a main-app highlight is not automatically a VS Code highlight.

## Done when

Read each finished section top to bottom and check every bullet:

- A user could point at it in the app within five seconds of reading it.
- It is one or two sentences (three for a highlight) in plain words, with no mechanism and no contrast against the old behaviour.
- It sits in the group its wording claims (a Fix names a symptom, a New names a capability) and no higher than the bullets above it in impact.
- Empty groups are absent.
- It appears only in the section whose runtime receives it.
- Its contributor is credited.
- The `title:` line names the release's headline change in two to six plain words.
- In the write-only branch, nothing else in the repo changed.
