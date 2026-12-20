# BiasBuster bug register

Living triage list: record new findings alongside owner problems before prioritizing fixes. Owner P14 allows for further unknowns. Append stable `BUG-NN` IDs. Check related entries before changes. Status: Open, Fixed or Won't fix with resolution note. A decision alone leaves the issue Open.

## Restart triage order

Priority labels below are separate from owner problem numbers in the table.

- P0 - Data safety: prevent missing schedules from stopping capture, assess the 2026 loss and improve change detection (BUG-24, BUG-25, BUG-11). Wait for owner reconciliation of `S:` and `E:` before automating FTP (BUG-18, BUG-20). Later steps cannot recreate missing audio.
- P1 - Unbreak the pipeline: reproduce and repair Python, update the XXL path and use the same schedule JSON on both sides (BUG-21, BUG-10, BUG-08). The viewer needs matching filenames and imported rows.
- P2 - Viewer repair: restore VTT captions and verify both weekly pages and automatic missing cloud generation (BUG-26, BUG-01). Check playback and pictures against a rebuilt week before redesign.
- P3 - Architecture decisions: choose the MP3 store and Python config, replace SQLite, compare static and dynamic delivery and plan the VPS split (BUG-18, BUG-14, BUG-23). Storage volume and server load constrain those choices.
- P4 - Bias surfaces: occurrence colors cannot establish bias. Evaluate AI summaries per segment before adding bias colors or dashboard widgets for most biased segments and most biased reporters by name (BUG-22).

## Owner decisions (2026-12-20)

- Keep Monday `%W` pending boundary proofs. Shell and Python must use the same dated schedule in `kjzz/`.
- `--html` should generate missing pictures unless `--noPics`. Batch pre-generation is optional despite conflicting README lines 551 and 740.
- Both bySegment and byChunk are first-class interim views without a bias score.
- Target Faster-Whisper-XXL with distil-large-v3 via machine-local `_custom.cmd`.

## Bug table

| ID | Status | Issue | Evidence / source of truth |
|---|---|---|---|
| BUG-01 | Open | Batch passes removed `--autoGenerate`. Verify automatic pictures per owner rule. | `KJZZ-db.py` long_options/getopt 2598-2600, README roadmap 0.9.13 |
| BUG-02 | Open | README query names `chunkFirst10/chunkLast10` stale | `KJZZ-db.py` usage 2496-2566 names `first10/last10` |
| BUG-03 | Open | `--html 42` parses as year 42 | `KJZZ-db.py:2668-2670` splits year and optional week on path separator |
| BUG-04 | Open | README `--useJpeg/--jpegQuality` removed | `--imgExt/--imgQuality` support png, webp, avif, jxl, jpg. Default webp q50 |
| BUG-05 | Open | README default stopLevel 4 stale | `KJZZ-db.py:215` defaults to 3, levels 0..3 from `data/stopWords.*` |
| BUG-06 | Open | `requirements.txt` incomplete and unpinned | `KJZZ-db.py:76,80,3084` imports missing `python-dateutil`, `regex` |
| BUG-07 | Open | Owner P12: prove first and last days survive week 00/01 and year transitions before changing canonical `%W`. Owner tested many cases and reports normal operation. | Shell `kjzz.sh:50-82` and SQL `strftime` use `%W`. README says ISO and `Chunk.week/TimeDict.week` use `isocalendar` at 428,466. Test the possible 2025 -1 offset, do not assume loss. |
| BUG-08 | Open | Owner requires identical schedule JSON for capture and Python. README repo root location is stale. | `kjzz.sh:553,85-98` uses `kjzz/` and latest eligible current-year file. Python HTML uses `KJZZ-schedule.json` under outputFolder at 154. Owner P10: `print` previews a week's renames after schedule updates, `--exec` applies them. |
| BUG-09 | Open | Dead/debug code at `KJZZ-db.py:3084-end` | Re-imports `regex` and prints hardcoded sample counts after successful runs. Top-level CLI from 2596 runs on import without a `__main__` guard. |
| BUG-10 | Open | Migrate deprecated faster-whisper batch to Faster-Whisper-XXL at `E:/GTP/transcript/faster-whisper-xxl`. | Legacy `E:/GPT` paths persist. `sd.webui` overrides the earlier venv setting. Custom `set model=` overrides `small` at 2605 via function at 2413. Missing custom file triggers template creation and exit. |
| BUG-11 | Open | Owner confirms cron every second. Earlier minute-based inference was wrong. | `kjzz.sh:3` agrees. Usage at 515 suggests minute cadence and README and line 624 show `0,1,30,31 * * * *`. |
| BUG-12 | Open | 0-byte MP3 crashes Whisper batch | README bug list. Chunks under 20kB warn at `minChunkSize`, `KJZZ-db.py:199` |
| BUG-13 | Open | Same show twice in one day shares one cloud | TODO `KJZZ-db.py:63` |
| BUG-14 | Open | Owner P5 and P7: design a non-SQLite database for projected word and statistics volume and planned queries. SQLite is prototype only. | `statistics` created at 532-558. Write coverage untraced, possibly unused. Replacement architecture undecided. |
| BUG-15 | Open | No tests, CI, lint or typecheck | README roadmap unit tests and gender-bias analysis unimplemented |
| BUG-16 | Open | Workspace reports not-a-git-repo despite `.git/` and `.gitignore` | Remote, branch and assume-unchanged state of `kjzz.db` unverified |
| BUG-17 | Open | Full-week clouds and misinformation heatmaps slow | Synonym dictionary load. Use `--noPics` or `--dryRun`. |
| BUG-18 | Open | Owner P1: reconcile storage, choose MP3 location and add a Python config file for the audio path. | Scripts, HTML and audio share the working tree. Ignored `kjzz/` outgrew `E:`. Full MP3 set on `S:` backup mirror awaits owner reconciliation. Python assumes local `kjzz/`. |
| BUG-19 | Open | Owner P2: slower transcription is an operational constraint. | Owner sold RTX 3090 and now uses a GTX 1060-class GPU. |
| BUG-20 | Open | Owner P3: streamline and automate downloads to `S:`. | Owner manually transfers MP3s by FTP from box9070. SSH costs too much on the storage VPS. |
| BUG-21 | Open | Owner P4: broken Python pipeline blocks most downstream work. Diagnose before refactoring. | Owner stopped improvements about a year ago. Exact failing step across import, stats, clouds and HTML remains unknown. |
| BUG-22 | Open | Owner P6: segment summaries and bias analysis missing. | Cloud size and color show frequency only. MisInfo link colors are preliminary. Scripts and dictionaries alone are insufficient. Owner wants AI analysis, bias colors and dashboard rankings. |
| BUG-23 | Open | Owner P8: slow, poorly designed schedule viewer. Keep `index.html` and weekly folders or choose dynamic technology? | Owner chose pure HTML for responsiveness but is dissatisfied. Dynamic pages add server load. Consider serving HTML and pictures from the owner's more powerful VPS with MP3 links to box9070. |
| BUG-24 | Open | Owner P9: high severity data loss. Missing current-year schedule stops all downloads. | Owner reports lost chunks from January 2026 to roughly August 2026. Assess exact gaps. `kjzz.sh:85-104` scans current-year files. The default filename did not prevent the reported outage. |
| BUG-25 | Open | Owner P11: manual schedule change detection is cumbersome. | Owner repeatedly clicks Next on kjzz.org and hand-builds JSON. Renamed or removed shows require a new schedule for the affected week. |
| BUG-26 | Open | Owner P13: live VTT subtitles do not display. | Owner reports regression at https://www.derewonko.com/kjzz/index.html and suspects a simple fix. Cause unconfirmed. |

## Unknowns

- Verify Git state, pinned dependency versions, local XXL installation and venv.
- Trace `getHtml` schedule selection with multiple dated files and `statistics` write coverage.
