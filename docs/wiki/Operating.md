# BiasBuster operating guide

## Cron

box9670 runs `kjzz.sh` every second, since 2023 (BUG-11). The README line
`0,1,30,31 * * * *` and the minute line printed by `kjzz.sh` usage are stale.
The script header says it must finish in under 1 second.

## Transfer

MP3s move from box9670 to `S:` by FTP, by hand. There is no sync job yet (BUG-20).
`S:` is meant to mirror `E:`. That mirror is not reconciled (BUG-18).

## Whisper batch flow

- Windows `cmd.exe` (not Git Bash)
- No args = interactive prompt
- Folder of `*.mp3` or file list
- Paths/model from machine-local `BiasBuster-whisper_custom.cmd` (canonical distil-large-v3)
- Binary home: `E:/GTP/transcript/faster-whisper-xxl`
- If custom file missing: batch writes template and exits
- GPU is GTX 1060-class, so a week takes longer than it did on the RTX 3090 (BUG-19)

## Command order: --import then --wordCloud/--html

1. `--import` chunks into DB
2. `--wordCloud` generates word cloud picture
3. `--html` generates BOTH weekly HTML pages (auto-gens missing pics unless --noPics)

The owner reports `KJZZ-db.py` broken, so this order is the intended one (BUG-21).

## --dryRun/--noPics/--force meanings

- `--dryRun`: skips DB commits and pictures
- `--noPics`: skips picture generation (faster, no images)
- `--force`: `--import` skips existing chunks unless forced re-import

## Schedules

Canonical in `kjzz/`: `KJZZ-schedule.json` + dated `KJZZ-schedule-YYYYMMDD*.json`.
Shell and Python must use the same file. Week numbering canonical = Monday `%W`.
README ROOT/ISO claims are stale.

When the station changes a show, write a new dated JSON for that week, then:

```bash
kjzz/kjzz.sh print 2026/02
kjzz/kjzz.sh print -e 2026/02
```

`print` lists the week's filenames. `-e` renames the chunks to the new titles.
A year with no loadable schedule downloads nothing (BUG-24).
