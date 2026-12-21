# Engineering principles, coder routing and stack craft

Before planning, writing, or reviewing code in this repository, read the applicable
craft skills in `E:/Users/eric/.agents/skills/` and the principles in
`E:/Users/eric/.agents/skills/pstack/`.

Principles are pstack leaves, loaded from `E:/Users/eric/.agents/skills/pstack/`. They carry `disable-model-invocation: true`
upstream and are deliberately invisible to the model catalog. Do not invoke
them with the Skill tool and do not edit them. Read the triggered file with
Read and carry its rule into the brief.

## Dispatch rule

1. The parent (orchestrator) reads the index below, picks the principles the
   task triggers, and reads those files in full before spawning.
2. Every subagent brief names each applied principle and pastes its operative
   rule. A subagent may also Read a leaf by path when the brief points to it;
   it must cite the principle and say which decision it changed. A citation
   with no decision behind it means the rule was named without being applied.
3. The reviewer enforces the principles named in the brief, not the whole
   index.

## Principle index

Paths are relative to `E:/Users/eric/.agents/skills/pstack/`.

### Planning and architecture

- `principle-subtract-before-you-add` - delete or simplify existing layers
  before adding anything new; design for observed usage, not imagined usage.
- `principle-outcome-oriented-execution` - converge on the target end state;
  do not preserve smooth intermediate states with throwaway adapters.
- `principle-model-the-domain` - encode the domain in a structure (typed
  model, registry, reducer) instead of scattered conditionals.
- `principle-type-system-discipline` - brand semantic primitives, parse
  external data at boundaries, derive from authoritative schemas, make
  illegal states unrepresentable.
- `principle-boundary-discipline` - validate and handle errors where data
  crosses a boundary; trust internal types; keep business logic pure.
- `principle-foundational-thinking` - choose core types and data structures
  first, isolate state shared by concurrent actors, scaffold tests/types
  before feature work.
- `principle-redesign-from-first-principles` - integrate a new requirement
  as if it had been foundational from day one; do not bolt it onto the old
  shape.
- `principle-laziness-protocol` - consolidate decisions to one source of
  truth; smallest diff that solves the problem wins.

### State and correctness

- `principle-make-operations-idempotent` - converge to the same end state
  regardless of partial prior runs; derive from existing state, keep
  leftovers recognizable, write temp + rename.
- `principle-separate-before-serializing-shared-state` - eliminate sharing
  first (own file, key, or branch per actor); serialize structurally only
  when sharing is a real invariant.
- `principle-encode-lessons-in-structure` - on the second repeat of an
  instruction, encode it as a lint, metadata, runtime check, or script
  instead of more text.
- `principle-prove-it-works` - verify against the real artifact, not a
  proxy or "it compiles"; on failure suspect your observation method.
- `principle-fix-root-causes` - reproduce first, fix the first wrong
  decision; a guard is a fix only when the state it handles is legitimate.
- `principle-attack-the-premise` - after two fixes sharing one premise fail
  the same gate, write the premise down and test it before fixing again.
- `principle-explain-the-number` - pre-write the decision/noise floor, name
  the limiter from a profile, rule out confounders before trusting a count.

### Implementation shape

- `principle-minimize-reader-load` - count layers between a question and
  its answer and hidden mutable state; inline one-caller wrappers; pass the
  30-second test.
- `principle-sequence-verifiable-units` - small units each ending in a
  verifiable state, ordered so the sequence proves itself.
- `principle-build-the-lever` - for non-trivial work, build the codemod,
  script, generator, or skill instead of working by hand; the tool is in
  the diff.

Deliberately not indexed (Matt's skills already state these): `tdd` covers
test-behavior-not-implementation; `codebase-design` covers
exhaust-the-design-space and migrate-callers-then-delete-legacy-apis;
`implement-spec` and `chief-of-staff` cover guard-the-context-window.

## Phase 2: Implementation (`implement-spec`, `chief-of-staff`, `coder`, `coder-fast`)

- **Coder subagent dispatch:** spawn parallel instances of `coder` (up to 6
  concurrent tickets) for standard or multi-file implementation work. Use
  `coder-fast` only for small, mechanical, single-file edits (renames, config
  tweaks, boilerplate tests). Never pick a coder by language or stack; load
  the matching stack craft skill instead.
- For stateful scripts, retries, or shared state, also carry
  `principle-make-operations-idempotent` and
  `principle-separate-before-serializing-shared-state` into the brief.
- Load the matching stack craft skill for the ticket's target stack tag:
  - `E:/Users/eric/.agents/skills/node-commonjs-craft/SKILL.md` (`[node]`)
  - `E:/Users/eric/.agents/skills/shell-craft/SKILL.md` (`[shell]`)
  - `E:/Users/eric/.agents/skills/msdos-craft/SKILL.md` (`[batch]`)
  - `E:/Users/eric/.agents/skills/react-craft/SKILL.md` (`[react]`)
  - `E:/Users/eric/.agents/skills/ecs-craft/SKILL.md` (`[ecs]`)
  - `E:/Users/eric/.agents/skills/python-craft/SKILL.md` (`[python]`)
  - `E:/Users/eric/.agents/skills/php-craft/SKILL.md` (`[php]`)
  - `E:/Users/eric/.agents/skills/sql-craft/SKILL.md` (`[sql]`)

### Race technique (swarm, not a skill)

When a ticket's outcome is contested or a previous attempt failed
verification, spawn N parallel implementer subagents on identical briefs,
each in its own worktree. Require a PASS / ISSUES / BLOCKED evidence report,
respawn once if the reported SHA is missing from the branch, rank all PASS
reports, and merge the best. Parent discretion; do not import `swarm` as a
skill.

## Phase 3: Review, final audit and retro (`reviewer`)

- `E:/Users/eric/.agents/skills/pstack/no-comments/SKILL.md` - strip
  redundant/narrating comments and enforce stack craft Hard Bans (no
  hardcoded literals, no scattered `process.env`, no chained test
  assertions).

### Proof bundle

The reviewer rejects any claim without a supporting artifact.

| Change type      | Required proof                                                              |
| ---------------- | --------------------------------------------------------------------------- |
| Code change      | Gate or test run output naming the targeted test file and a diff stat       |
| Skill/doc change | Full suite output from the repo's check command and a list of changed files |
| Release          | Output from the repo's release-evidence script if it has one                |

### Comments: ratchet, do not ban

Comments are non-binding and go stale. A comment explaining a workaround suggests the code needs restructuring.

- Freeze the narrating comment count per area as a baseline. Lower it as the count drops. Never raise it.
- Protect file-top module comments and comments directly above declarations. Never count either.
- Exempt trailing inline comments, Markdown and other prose.
- Warn first. Once the count reaches zero or the baseline, fail only on increases.

### Repeat-to-rule loop

Act on the second occurrence of the same agent mistake or a repo-wide count showing live misuse. Skip hypothetical mistakes.
Add a deterministic rule that warns and a codemod for existing occurrences.
Promote warnings to errors in the same change only if the codemod brings the count to zero. Otherwise, promote when a follow-up reaches zero.
