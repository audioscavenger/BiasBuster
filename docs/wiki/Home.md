# BiasBuster wiki home

## What is BiasBuster?

Web app to surface and call out biases in NPR programming, using KJZZ.
No package, tests, CI, lint, or typecheck config. Active since 2023-10-01; KJZZ only today.

Live: https://www.derewonko.com/kjzz/index.html. Weeks 48-51 are hosted and the
index starts at week 49. Pipeline + viewer claimed working 0.9.0-0.9.15, but the
owner reports the Python script broken (BUG-21). Bias scoring is not done.

## Key documentation links

- **Vision** - Bias surfaces, dashboard, hosting split
- **Pipeline** - Download, FTP, transcribe, import, analyze, publish
- **Weekly programme pages** - Both bySegment + byChunk per week (interim viewer)
- **Operating** - Cron, FTP and batch flow
- **Troubleshooting** - Known issues and fixes
- **Known issues** - Summary of BUG-01..BUG-26

## Technical depth

See `../docs/README.md` for technical documentation (one home per fact, canonical CLI/commands).

## Pipeline

See Pipeline.md for the plain-language flow.

## Operating

See Operating.md for cron, whisper batch, and command meanings.

## Troubleshooting

See Troubleshooting.md for 0-byte mp3 crash, <20kB chunk warning, slow clouds, and bare --html 42.

## Known issues

See Known-issues.md for BUG-01..BUG-26 summary with link to ../quirks-and-bugs.md.
