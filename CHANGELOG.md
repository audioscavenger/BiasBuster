# Changelog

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
