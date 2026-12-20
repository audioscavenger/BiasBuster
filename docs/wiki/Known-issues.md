# BiasBuster known issues

## Summary of BUG-01..BUG-26

| ID | Title |
|---|---|
| BUG-01 | `--autoGenerate` removed from parser |
| BUG-02 | README query names stale |
| BUG-03 | `--html 42` parses as year=42 |
| BUG-04 | README `--useJpeg/--jpegQuality` removed |
| BUG-05 | README default stopLevel 4 stale |
| BUG-06 | `requirements.txt` incomplete/unpinned |
| BUG-07 | Week numbering: prove `%W` boundaries before changing it |
| BUG-08 | Schedule location/loading conflict (intent: kjzz/ dated canonical) |
| BUG-09 | Dead/debug code KJZZ-db.py:3084-end |
| BUG-10 | Whisper path still `E:\GPT`; target is `E:/GTP/transcript/faster-whisper-xxl` |
| BUG-11 | Cron docs stale: live cron is every second |
| BUG-12 | 0-byte mp3 crashes whisper batch |
| BUG-13 | Same show twice shares one word cloud |
| BUG-14 | SQLite is a prototype; store for full word/stat volume undecided |
| BUG-15 | No tests/CI/lint/typecheck exist |
| BUG-16 | Not-a-git-repo despite `.git/` present |
| BUG-17 | Full-week clouds slow (synonym dict) |
| BUG-18 | MP3 store split across `E:` and `S:`; Python has no audio-path config |
| BUG-19 | GPU downgraded to GTX 1060-class |
| BUG-20 | FTP copy to `S:` is manual |
| BUG-21 | `KJZZ-db.py` broken; blocks import, clouds, HTML |
| BUG-22 | No AI segment summary or real bias analysis |
| BUG-23 | Weekly HTML slow; static vs dynamic, and VPS split, undecided |
| BUG-24 | Missing current-year schedule downloads nothing; 2026 chunks lost |
| BUG-25 | Schedule changes found by hand on kjzz.org |
| BUG-26 | Live VTT captions do not display |

Owner restart adds BUG-18..BUG-26. Triage order is in the register: data safety,
then the broken pipeline, then the viewer, then architecture choices, then bias surfaces.

## Single source of truth

All evidence and details: `../quirks-and-bugs.md`

Do not duplicate evidence here - just IDs+titles+link.
