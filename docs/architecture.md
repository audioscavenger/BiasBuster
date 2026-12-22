# BiasBuster architecture

## 3 entrypoints

### kjzz.sh (Linux cron downloader)

- Runs on box9670, the owner's 2TB Linux VPS, since 2023
- `ROOT`=script directory (`kjzz/`)
- `TZ=America/Phoenix`
- 30-min chunks from `https://kjzz.streamguys1.com/kjzz_mp3_128`, written to `kjzz/year/week/`
- Needs: `jq`, `curl`, GNU `date`, `getopt`
- Sleep-skips Blues/Jazz musical shows; PID lock; cron is every second (BUG-11)
- Shell and Python must read the same schedule JSON

### BiasBuster-whisper.cmd + machine-local custom cmd

- Windows `cmd.exe` batch (not Git Bash)
- Calls Faster-Whisper-XXL (canonical model distil-large-v3 via `_custom.cmd`)
- Binary home: `E:/GTP/transcript/faster-whisper-xxl` (owner spelling is GTP)
- GPU is GTX 1060-class (BUG-19)
- Then calls `python KJZZ-db.py`

### KJZZ-db.py

- Single ~3119-line script (GPLv2), no `__main__` guard
- Owner reports the script broken (BUG-21)
- Prototype SQLite `./kjzz.db`; a non-SQLite store is wanted (BUG-14)
- Output under `./kjzz/` (schedules in `kjzz/`, HTML pages under `kjzz/YYYY/W/`)
- Assumes MP3s live in local `kjzz/`; it needs a config path (BUG-18)
- Stopwords in `data/`
- Font: `fonts/Quicksand-Bold.ttf`

## Pipeline order

1. box9670 downloads the MP3.
2. Owner copies MP3s by FTP to `S:` (manual, BUG-20).
3. Windows transcribes to `.text`.
4. `--import`, then `--wordCloud` and `--html`.
5. HTML and pictures upload to the same box9670 folder as the MP3s. nginx (swag) serves them.

`S:` is a backup mirror of `E:`. The two are not reconciled, and `E:` cannot hold every MP3 (BUG-18).

Wishlist: website and pictures move to another powerful VPS the owner owns, with MP3 links pointing at box9670 (BUG-23).

## Outputs

- Word-cloud pictures per programme+Day under `kjzz/YYYY/W/`
- Weekly HTML: BOTH `index-bySegment.html` and `index-byChunk.html` per week
- Misinformation graphs/heatmaps (interim proxy)
- Live: https://www.derewonko.com/kjzz/index.html (weeks 48-51, index starts at 49)

## Root directory

- Dump of binaries, archives, logs, `kjzz.db`
- `tmp/` is scratch space
- `kjzz/KJZZ-doc.sh` is notes, not code
- Schedules canonical in `kjzz/` (README "moved to ROOT" claim is stale)
