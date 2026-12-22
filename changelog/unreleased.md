---
title: Cadence schedules and changelog tooling
---

## App

### New

- Generate `KJZZ-schedule-*.json` from the NPR Cadence API with `kjzz/cadence_schedule.py` and its `probe`, `generate`, `verify`, and `week` subcommands.
- Normalize programme titles by replacing characters in `[_-?:/"']` with spaces, trimming the ends, and expanding `&` to `and`. Keep commas, exclamation marks, and periods.
- Add the `programme_titles` dictionary to `kjzz.db`.
- Record 34,494 episodes across 59 titles from 2020-01-01 through 2026-12-21 in `kjzz/cadence-inventory-2020-2026.json` and `kjzz/cadence-inventory-2020-2026.md`.
- Seed `programmes` and `programme_names` with `kjzz/seed_programmes.py`, using the Cadence inventory as the source of truth for 59 titles across 54 programmes.
- Merge "PRI's The World" and "The World" into one programme.
- Group all 3 names for "It's Been a Minute" under one programme.
- Treat "Weekend Edition" as the former name of "Weekend Edition Sunday" and keep "Weekend Edition Saturday" separate.
- Add `description` and `url` columns to `programmes`. Seed both for [Snap Judgment](https://snapjudgment.org/) and leave them `NULL` for other programmes.
- Add the generated sample `kjzz/KJZZ-cadence-20240415.json`.
- Define project terms in `GLOSSARY.md`.
- Document BUG-01 through BUG-26 and P0-P4 triage in `docs/quirks-and-bugs.md`.
- Add the project vision in `docs/wiki/Vision.md`.
- Document Coder Routing & Stack Craft in `docs/engineering-principles.md`.
- Add agent setup instructions in `docs/agents/`.

### Improvements

- Switch the `KJZZ-db.py` license header and `LICENSE` from GPLv2 to MIT. (uncommitted)
- Update `kjzz.sh` in commit `54cc04e` on 2025-09-04.

### Fixes

- Correct "The New York Radio Hour" to "The New Yorker Radio Hour" in `KJZZ-schedule-20240415.json`, `KJZZ-schedule-20240603.json`, `KJZZ-schedule-20240610.json`, and `KJZZ-schedule-20250101.json`.
- Correct "Snap Judgement" to "Snap Judgment" in Cadence output, the title dictionary, and seeded names. (database change, backup in backup/kjzz.db.bak-20261221)

### Misc

- Replace `kjzz/KJZZ-Schedule-202404.html` with `KJZZ-Schedule-20240415.html` and `KJZZ-Schedule-20240415-old.html`. (uncommitted)
