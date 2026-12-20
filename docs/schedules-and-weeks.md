# Schedules and weeks

## Schedule loading

Canonical location: `kjzz/` (NOT repo root; README "moved to ROOT" claim is stale).

- `kjzz/KJZZ-schedule.json` plus dated `kjzz/KJZZ-schedule-YYYYMMDD*.json`
- Shell loader (`kjzz.sh:85-98`) picks latest current-year file whose week <= current week
- Python HTML (`KJZZ-db.py:154`) uses `jsonScheduleFile` under `outputFolder` (`kjzz/`)
- Shell and Python must read the same schedule JSON (BUG-08)

## Updating a schedule

JSON is built by hand from the kjzz.org schedule page. Finding a change means clicking Next through the weeks (BUG-25). A renamed or deleted show needs a new JSON for that week.

`kjzz.sh print YYYY/WW` lists the week's filenames. `print -e` (or `--exec`) renames existing chunks to the new titles. This is a working capability, not a bug.

If the current year has no schedule the shell can load, it downloads nothing. Chunks from January 2026 through about August 2026 were lost that way (BUG-24).

## Week numbering

Canonical = Monday `%W` (shell/SQL, `strftime('%W')`). README "ISO week" wording is stale. Owner P12: the script normally works and has been tested on many cases. Keep `%W` unless a proof shows a lost first or last day. Do not treat BUG-07 as "fix `%W`".

- Shell/SQL: Monday `%W` (`kjzz.sh:50-79`, `KJZZ-db.py:148-152`)
- `Chunk.week`/`TimeDict.week`: `date.isocalendar().week` (`KJZZ-db.py:428,466`) - open split, do not unify blindly (BUG-07)
- Week 00 exists when Jan 1 is not Monday. Week 00 vs 01 can drop the first or last days of a year. Prove those boundaries before changing anything.
- 2025 folders may need `-1` shift (`kjzz.sh:64`). Test it; do not assume the folders are wrong.

## Cross-refs

BUG-07, BUG-08, BUG-24, BUG-25
