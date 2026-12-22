#!/usr/bin/env python3
"""Fail if a text file contains an en dash (U+2013) or em dash (U+2014).

Ruff RUF001-003 flags the en dash but not the em dash, so this script
closes that gap. ASCII source only: the dashes are built with chr().
"""

import sys

# Names keyed by the code point so the report says which dash was found.
DASHES = {
  chr(0x2013): "en dash",
  chr(0x2014): "em dash",
}


def check_file(path):
  """Print each dash hit as path:line:col: en/em dash. Return hit count.

  Exit-code convention is owned by main: this returns a count, or raises
  OSError / UnicodeError when the file cannot be read as UTF-8.
  """
  hits = 0
  with open(path, encoding="utf-8") as handle:
    for line_no, line in enumerate(handle, start=1):
      for col, char in enumerate(line, start=1):
        name = DASHES.get(char)
        if name is None:
          continue
        print(f"{path}:{line_no}:{col}: {name}", file=sys.stderr)
        hits += 1
  return hits


def main(argv):
  """Check every path in argv. Exit 0 clean, 1 dashes found, 2 unreadable."""
  found = 0
  for path in argv:
    try:
      found += check_file(path)
    except (OSError, UnicodeError) as err:
      print(f"{path}: {err}", file=sys.stderr)
      return 2
  return 1 if found else 0


if __name__ == "__main__":
  sys.exit(main(sys.argv[1:]))
