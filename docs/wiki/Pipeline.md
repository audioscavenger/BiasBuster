# BiasBuster pipeline

## Plain-language flow

### 1. Download

`kjzz.sh` on box9670 (2TB Linux VPS) pulls KJZZ audio in 30-min chunks from
`https://kjzz.streamguys1.com/kjzz_mp3_128` and names them `kjzz/year/week/chunk.mp3`.
Musical programming is ALWAYS excluded from capture - shows with Jazz/Blues in the title are sleep-skipped by `kjzz.sh`, so BiasBuster covers KJZZ spoken/news/talk programming only, never music shows.

Requires: `jq`, `curl`, GNU `date`, `getopt`

### 2. Transfer

Owner copies the MP3s by FTP from box9670 to the `S:` drive. SSH costs too much
on that VPS. The copy is manual (BUG-20). `S:` mirrors `E:`, and the two are not
reconciled (BUG-18).

### 3. Transcribe

Windows batch (`BiasBuster-whisper.cmd` + machine-local custom) calls
Faster-Whisper-XXL (canonical model distil-large-v3) at
`E:/GTP/transcript/faster-whisper-xxl` to produce transcripts.

Requires: `cmd.exe` (not Git Bash), Faster-Whisper-XXL

### 4. Import

`.text` files on disk are imported via `python KJZZ-db.py --import`.
The owner reports this script broken (BUG-21).

Options: `--folder`, `--text "path/to/file.text"`, `--model`, `--force`

### 5. Analyze

Run word clouds, misinformation heatmaps, or HTML weekly pages.

Options: `--wordCloud`, `--html`, `--noPics`, `--dryRun`

Word-cloud grain: per programme+Day merged across its 30-min chunks that day/week.
--html auto-generates missing pictures unless --noPics.

### 6. Publish

HTML and pictures upload to the same box9670 folder as the MP3s. nginx (swag) serves them.

Output: BOTH `index-bySegment.html` and `index-byChunk.html` per week (equal
first-class). Week page is interim viewer only (no bias score yet); word clouds +
misInfo are interim visual proxies.

Live: https://www.derewonko.com/kjzz/index.html (weeks 48-51, index starts at 49).
Wishlist: site and pictures on a second VPS, MP3 links left on box9670.
