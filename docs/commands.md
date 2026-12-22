# BiasBuster commands

## Full verified command table

```bash
python KJZZ-db.py --help
python KJZZ-db.py --import --folder kjzz/2023/40 --model distil-large-v3 [--force]
python KJZZ-db.py --import --text "path/to/file.text" --model distil-large-v3
python KJZZ-db.py -q title|first10|last10|countByYearByWeek|countByDay|countByTitle|first|last [-p]
python KJZZ-db.py -q "select ... from schedule"
python KJZZ-db.py -g year=2023+week=42+title="Freakonomics"+Day=Sun --wordCloud [--dryRun] [--noPics] [--force]
python KJZZ-db.py --html 2023/42 [--byChunk]
python KJZZ-db.py --rebuildThumbnails 2023/41
python KJZZ-db.py --listLevel 0,1
kjzz/kjzz.sh {disable|enable|stop|start|print} [-v] [-d] [-j schedule.json]
```

### Notes

- `--dryRun` skips DB commits and pictures
- `--import` skips chunks already in DB unless `--force`
- `-q` names: `first10/last10` (not README `chunkFirst10/chunkLast10`)
- `countByYearByWeek` alias `byybw` missing in README
- Raw SQL queries allowed in `-q`
- `-g` selectors joined with `+`, keys case-sensitive: `Day=` not `day=`
- `--html` needs `year/week`; bare `42` parses as year 42 (BUG-03). Emits BOTH bySegment and byChunk pages; auto-generates missing wordCloud pictures unless --noPics
- `--html` requires imported rows + schedule JSON in `kjzz/`
- Live pages: https://www.derewonko.com/kjzz/index.html (weeks 48-51, index starts at week 49)
- `kjzz.sh` actions: `disable|enable|stop|start|print`
- `print` takes `YYYY-MM-DD` or `YYYY/WW` and lists that week's filenames. `-e|--exec` renames them. After a new schedule JSON, run `print` for the week, then `-e` to rename chunks to the new titles.
- Cron on box9670 is every second (BUG-11). README `0,1,30,31 * * * *` and the minute line in `kjzz.sh` usage are stale.
- No test/lint/typecheck/build commands exist
- Week numbering canonical = Monday `%W` (BUG-07); schedule JSON in `kjzz/` (BUG-08)

### Whisper batch notes

- cmd.exe not Git Bash
- No args = interactive prompt
- Folder of `*.mp3` or file list
- Paths/model from machine-local `BiasBuster-whisper_custom.cmd` (canonical distil-large-v3)
- Binary home: `E:/GTP/transcript/faster-whisper-xxl`
