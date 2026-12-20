# BiasBuster dependencies

## Top-level imports

- `rich` (line ~80)
- `python-dateutil` (line 80)
- `regex` (lines 76, 3084)

## Lazy plotting-only

- `numpy`, `pandas`, `matplotlib`, `seaborn`, `wordcloud`, `pngquant`, `pillow`
- Plus `avif/jxl` plugins

## Requirements.txt issues

- Incomplete and unpinned
- Missing `python-dateutil` and `regex` (both imported)
- Lists unused `PyOptipng`
- No versions pinned
- README-only deps: `pillow-avif-plugin`, `pillow-jxl-plugin`, `jxlpy`, `PySide2` not in requirements

## External binaries

- Faster-Whisper-XXL. Owner's new location: `E:/GTP/transcript/faster-whisper-xxl` (GTP is the owner's spelling). The batch still hardcodes `E:\GPT\Faster-Whisper-XXL\faster-whisper-xxl.exe` (BUG-10).
- `venv E:\GPT\sd.webui` overrides the line above
- GPU is GTX 1060-class. The RTX 3090 was sold, so transcription is slower (BUG-19).
- Optional `busybox.exe` on PATH
- `pngquant` for PNG
- `jq` on Linux

## Transcription (canonical)

- Canonical: Faster-Whisper-XXL with distil-large-v3, set via machine-local
  `BiasBuster-whisper_custom.cmd` (`set model=distil-large-v3`)
- The older faster-whisper install is deprecated. Point the batch at the GTP path above.
- `small` is documented comparison baseline only, not canonical
- Model default `small` in code (line 124) overwritten by parsing `set model=` from custom cmd (2605, func 2413)
- Missing custom file: batch writes template and exits

## Cross-refs

BUG-06, BUG-10, BUG-19
