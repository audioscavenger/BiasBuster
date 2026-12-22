# Changelog

## [0.9.22] - 2026-12-22

### Fixes

- Restore `kjzz.db` from `backup/kjzz.db.bak-20261221`, replacing the git-tracked fossil database.

### Misc

- Re-seed `programme_titles`, `programmes`, and `programme_names` in the restored database (58 dictionary rows, 54 programmes, 59 names).
- Regenerate `scripts/kjzz-db-schema.sql` and `scripts/kjzz-db-schema.json` from the restored, re-seeded database.
- Delete the incorrect fossil-based `scripts/kjzz-db-schema-0.9.21.sql`.

## [0.9.21] - 2026-12-22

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

## [0.9.14] - 2025-03-19

### New

- Import individual MP3 files with `BiasBuster-whisper.cmd`.

### Improvements

- Update Python calls in `BiasBuster-whisper.cmd`.
- Collect all SQL statements in one dictionary.
- Print line numbers in info, error, and warning messages.
- Simplify `generateHtml()`.
- Use `genTitle` and `gettextDict` throughout `KJZZ-db.py`.
- Store the station name in a variable.

### Fixes

- Check each image with `is_file()`.

### Misc

- 0.9.13 (untagged): Support multiple schedule files in `kjzz.sh`.
- 0.9.13 (untagged): Add 3 parameters to `kjzz.sh`.
- 0.9.13 (untagged): Show the previous and next programmes in `kjzz.sh --help`.
- 0.9.13 (untagged): Support AVIF, WebP, and JPEG XL in `saveImage()` through Pillow plugins.
- 0.9.13 (untagged): Detect `yearNumber` from `inputFile`.
- 0.9.13 (untagged): Add the `Chunk` class.
- 0.9.13 (untagged): Handle `weekNumber`.
- 0.9.13 (untagged): Add year navigation to the UI and `index_template.html`.
- 0.9.13 (untagged): Switch week numbering to `%W` to fix the ISO week and year bug with `%V` and `%G`.
- 0.9.13 (untagged): Rename schedule files to `KJZZ-schedule-YYYYMMDD.json`.
- 0.9.13 (untagged): Move schedule files to the root of `kjzz/`.
- 0.9.13 (untagged): Revise `--help`.
- 0.9.13 (untagged): Generate pictures with `--html` by default unless `--noPics` is set.
- 0.9.13 (untagged): Rename `ui-child` and `style-child` to `ui-iframe` and `style-iframe`.
- 0.9.13 (untagged): Update `BiasBuster-whisper.cmd` for Faster-Whisper-XXL r245.2 with `distil-large-v3`.
- 0.9.13 (untagged): Stop logging each download in `kjzz.sh`.
- 0.9.13 (untagged): Remove `--autoGenerate`.

## [0.9.12] - 2025-02-25

### Fixes

- Fix bugs.

### Misc

- Tag 0.9.12 was placed on the broken 0.9.13 WIP commit.

## [0.9.11] - 2023-12-14

### New

- Keep audio playing during navigation with an iframe.
- Add a front page with year navigation in `index_template.html`.

### Improvements

- Disable the link checker until it is ready for production.
- Render `navBar` from an inline template tag with `updateNavBar()` and `interpolate()`.
- Use UTF-8 throughout the project.

### Fixes

- Pass actual start and stop times and `chunkName` in records.
- Add the `TimeDict` class.
- Merge `getText()` and `getChunkNames()` into `getChunks()`.
- Color segments according to the presence of `bias` or `misInformation`.

## [0.9.10] - 2023-12-08

### New

- Add `--noPics` to skip picture generation.
- Add `--force`.
- Add `saveImage()` and `saveThumbnail()`.
- Allow users to hide the lightbox.
- Generate both `byChunk` and `bySegment` HTML pages.

### Improvements

- Store SQLite temporary data in memory with `PRAGMA temp_store=2`.
- Create and test database indexes.
- Store `misInfo` statistics as text.
- Move `stopLevels` from Python to text files in `data/`.
- Refactor `dictStopWords`.
- Rewrite `loadDictHeatMap()` to address slow synonym loading.
- Simplify info messages.
- Add JPEG output, then drop it because it performed worse than WebP.

### Fixes

- Generate a separate image for each `startTime` when the same programme appears more than once in a segment.
- Enable closed captions by default as a workaround.

## [0.9.9] - 2023-11-30

### New

- Generate both `byChunk` and `bySegment` HTML pages.
- Link the two views so users can switch between them.
- Add tooltips.
- Generate thumbnails for schedule pictures.
- Check whether the previous and next weeks exist using XHR.
- Load images lazily.
- Add OpenPlayerJS for MP3 playback with closed captions.
- Add Font Awesome 6.
- Append `?value` to custom CSS and JavaScript URLs to invalidate cached files.
- Open images on click.
- Add an inline template tag.

### Improvements

- Split `genHtml()` into smaller functions.

### Fixes

- Fix header and OpenPlayer transparency.
- Fix `--rebuildThumbnails`.

## [0.9.8] - 2023-11-26

### New

- Generate an HTML table from the JSON schedule with `--html` and `--byChunk`.
- Complete the week 46 import.
- Add `--autoGenerate`.
- Add `--dryRun`.
- Freeze table headers during scrolling.
- Link to the previous and next weeks.
- Add `--silent`.
- Show progress bars.

### Fixes

- Fix the `Tcl_AsyncDelete` thread error.
- Close plots with `plt.close()` to save memory.
- Allow calls to `wordCloud` and `genWordCloud` from anywhere.
- Rebuild word cloud PNG titles when needed.
- Standardize logging levels with `verbose=1` by default.
- Set the default `stopLevel` to 4.
- Generate missing pictures automatically.

### Misc

- Release notes bundle 0.9.6-0.9.8.

## [0.9.7] - 2023-11-22

### Improvements

- Standardize logging with `--silent` and a default of `verbose=1`.

## [0.9.6] - 2023-11-22

### New

- Generate an HTML table from the JSON schedule.
- Add `--html` and `--byChunk`.

## [0.9.5] - 2023-11-19

### New

- Tag the initial work-in-progress snapshot as `0.9.5`. No detailed notes survive. See the Git history.
