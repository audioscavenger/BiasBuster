# BiasBuster Data Model

## Filename Contract

`KJZZ_YYYY-MM-DD_Ddd_HHMM-HHMM_Title.text`

- 8 fields after `[_-]` split, else `ValueError` (KJZZ-db.py:458-461)
- DB reads `.text` only (chunkInputExt line 142)
- HTML player uses `.vtt`

## Database

- SQLite `./kjzz.db` (KJZZ-db.py:119)
- `db_init` creates `schedule`/`statistics` tables if missing (311-334, 532-558)
- No migration runner
- `kjzz.db` was `git update-index --assume-unchanged`
- `.gitignore` ignores `kjzz/*`, `*.png`, `*.log`, `*.txt`, then un-ignores `data/*`, `assets/*`, `fonts/*`, `kjzz.sh`, schedule JSON

## Statistics Table

- Created (532-558) but how fully it is written is untraced, possibly dead (BUG-14)