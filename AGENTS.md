# BiasBuster

KJZZ public-radio bias analysis. No package, tests, CI, lint, or typecheck config.
Trust executable code over README: README help/examples are stale. Live CLI is
`KJZZ-db.py` `usage()`/`getopt` (~lines 2496-2600). Run `python KJZZ-db.py --help`.

## Entrypoints

- `kjzz/kjzz.sh` - Linux cron downloader on 2TB VPS box9670, since 2023. Cron is
  every second (BUG-11). `ROOT`=script dir, `TZ=America/Phoenix`, 30-min chunks from
  `https://kjzz.streamguys1.com/kjzz_mp3_128` into `kjzz/year/week/`. Needs `jq`,
  `curl`, GNU `date`/`getopt`. Shell and Python must share one schedule JSON.
- `KJZZ-db.py` - single ~3100-line script (no `__main__` guard; CLI is top-level, and
  the module bottom re-imports `regex` and prints sample counts on every successful run.
  Do not import it as a module.) Owner reports the script broken (BUG-21).
- `BiasBuster-whisper.cmd` + machine-local `BiasBuster-whisper_custom.cmd` - Windows
  transcribe batch (cmd.exe, not Git Bash). Calls Faster-Whisper-XXL, then `KJZZ-db.py`.

Root is a dump (binaries, archives, logs, `kjzz.db`); `tmp/` is scratch;
`kjzz/KJZZ-doc.sh` is notes, not code.

## Pipeline order

download mp3 on box9670 -> FTP to `S:` (manual, BUG-20) -> whisper -> `.text` ->
`--import` -> `--wordCloud`/`--html` -> upload HTML+pictures beside MP3, nginx/swag.
`S:` mirrors `E:` but is not reconciled (BUG-18). Wishlist: site+pictures on a
second VPS, MP3 links stay on box9670 (BUG-23).

## Commands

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

- `--dryRun` skips DB commits and pictures. `--import` skips chunks already in DB unless `--force`.
- `--html` needs `year/week`; bare `42` parses as year (BUG-03). Emits BOTH bySegment and byChunk pages; auto-generates missing wordCloud pictures unless --noPics.
- Live host: https://www.derewonko.com/kjzz/index.html (weeks 48-51, index starts at 49).

## Gotchas an agent will miss

- Filename contract (8 fields after `[_-]` split, else `ValueError`):
  `KJZZ_YYYY-MM-DD_Ddd_HHMM-HHMM_Title.text`. DB reads `.text` only; HTML player uses `.vtt`.
- Transcription canonical: Faster-Whisper-XXL, distil-large-v3, via machine-local
  `BiasBuster-whisper_custom.cmd`. Binary home: `E:/GTP/transcript/faster-whisper-xxl`
  (owner spelling GTP). GPU is GTX 1060-class, slower (BUG-19). `small` is a comparison baseline only. Missing custom file: batch writes a template and exits.
- Week numbering canonical = Monday `%W` (shell/SQL). Keep it unless boundary
  proofs show loss (BUG-07). `Chunk.week`/`TimeDict.week` use `date.isocalendar().week`.
- Schedules canonical in `kjzz/`: `kjzz/KJZZ-schedule.json` + dated
  `kjzz/KJZZ-schedule-YYYYMMDD*.json`. README ROOT claim is stale. Python HTML reads
  single `KJZZ-schedule.json` under outputFolder (`kjzz/`). After a new schedule,
  `print` previews a week and `-e` renames chunks.
- DB is prototype SQLite `./kjzz.db`, tables `schedule`/`statistics` created if missing. No migrations. A non-SQLite store is wanted (BUG-14). Python assumes local `kjzz/` for MP3s; it needs a config path (BUG-18). `kjzz.db` was `git update-index --assume-unchanged`; `.gitignore` ignores `kjzz/*`, `*.png`, `*.log`, `*.txt`, then un-ignores `data/*`, `fonts/*`, `kjzz.sh`, schedule JSON. This workspace reports not-a-git-repo despite `.git/` existing - verify before relying on git.
- `requirements.txt` is incomplete and unpinned: missing `python-dateutil` and `regex`
  (both imported), lists unused `PyOptipng`. Actual top-level imports: `rich`, `dateutil`,
  `regex`. Lazy (plotting only): `numpy`, `pandas`, `matplotlib`, `seaborn`, `wordcloud`,
  `pngquant`, `pillow` (+ avif/jxl plugins). External: CUDA Faster-Whisper-XXL, `pngquant`, `jq`.
- Stopwords: levels 0..3 from `data/stopWords.*`, default `stopLevel=3`. Selectors use `+`;
  gettext keys are case-sensitive (`Day=`, not `day=`). Default image is webp q50 (`--imgExt`, `--imgQuality`).
- Musical programming is ALWAYS excluded at capture: musical shows matching `Jazz`/`Blues` are sleep-skipped. Same show twice in one day shares one word cloud (known TODO).
- Costs: full-week word clouds / misinformation heatmaps are slow (synonym dict load); use `--noPics`/`--dryRun`.
  0-byte mp3 crashes the batch. Chunks under 20kB warn.
- `.cmd` files must stay CRLF. Python/shell are LF.
- Logging is `-v`/`-vv`/`-vvv`/`--silent` (default verbose=1), not the `logging` module.
- Weekly HTML endgoal: BOTH bySegment and byChunk pages are equal first-class outputs; week page is
  INTERIM VIEWER only (no bias score yet); word clouds + misInfo graphs are interim visual proxies.
  Real bias/gender/agenda scoring (bias_score.py etc.) is future work.
- Word-cloud grain: per programme+Day merged across its 30-min chunks that day/week; --html
  auto-generates missing pictures unless --noPics. Per-chunk clouds are not the endgoal picture.
  Batch pre-generation loop optional/convenience, not required.
- Full bug register: `docs/quirks-and-bugs.md` - check it before changing CLI flags, week
  numbering, schedules, dependencies, or the whisper batch. Do not reintroduce documented
  stale README behaviour.

## Agent skills

### Issue tracker

Issues and specs live in the Gitea repo `audioscavenger/BiasBuster` Issues on gitea.derewonko.com, accessed via the Gitea MCP server tools. See `docs/agents/issue-tracker.md`.

### Domain docs

Single-context layout: `GLOSSARY.md` + `docs/adr/` at repo root (created lazily). See `docs/agents/domain.md`.

## Engineering Principles, Coder Routing & Stack Craft

Read [docs/engineering-principles.md](docs/engineering-principles.md) before planning, writing, or reviewing code: it lists the applicable `E:/Users/eric/.agents/skills/pstack/` principle and stack-craft skills per phase, coder subagent dispatch rules, and the review/retro skills. Load the matching stack-craft skill for the ticket's target stack tag.


## Changelog

- `changelog/` is read-only: a fix, feature, or merged PR lands without a changelog line. Release notes are written only when the maintainer asks, through the `update-changelog` skill.
- Load the `communication-style` skill once, at the start of the session, before your first reply.
