# BiasBuster troubleshooting

## 0-byte mp3 crash

- 0-byte mp3 crashes whisper batch (BUG-12)
- Chunks under 20kB warn (minChunkSize KJZZ-db.py:199)

## <20kB chunk warning

- Warning threshold at 20kB minimum size

## Missing custom cmd template

- If `BiasBuster-whisper_custom.cmd` missing: batch writes template and exits
- Point the batch at `E:/GTP/transcript/faster-whisper-xxl` (BUG-10)

## Python script broken

- Owner reports `KJZZ-db.py` broken. Improvement stopped about a year ago (BUG-21).
- Import, clouds and weekly HTML all go through that script, so a failure there blocks the viewer.

## VTT captions missing

- Live pages do not show `.vtt` subtitles (BUG-26)
- Host: https://www.derewonko.com/kjzz/index.html
- Owner suspects an easy fix. Cause is not confirmed.

## Nothing downloads

- A missing current-year schedule makes `kjzz.sh` download nothing (BUG-24)
- Chunks from January 2026 through about August 2026 were lost this way
- Check `kjzz/` for a `KJZZ-schedule-YYYYMMDD.json` dated in the current year

## Slow full-week clouds

- Full-week word clouds / misinformation heatmaps slow (synonym dict load) (BUG-17)
- Use `--noPics/--dryRun` to speed up
- --html auto-gens missing pics unless --noPics
- GPU is GTX 1060-class, so transcription is slower too (BUG-19)

## Bare --html 42 = year

- `--html 42` parses as year=42 not week (BUG-03)
- Require `year/week` format or handle bare week clearly

## Schedules / weeks

- Schedule location conflict (BUG-08): canonical `kjzz/`, README ROOT stale
- Week numbering split `%W` vs `isocalendar` (BUG-07): `%W` stays canonical until a boundary proof shows lost days
- Finding a schedule change means clicking Next on kjzz.org (BUG-25)

## BUG reference map

- 0-byte mp3 -> BUG-12
- <20kB chunk -> BUG-12
- Missing custom cmd -> BUG-10
- Python broken -> BUG-21
- VTT captions -> BUG-26
- No downloads -> BUG-24
- Slow clouds -> BUG-17
- Slow transcription -> BUG-19
- `--html 42` -> BUG-03
- Schedules -> BUG-08
- Weeks -> BUG-07
