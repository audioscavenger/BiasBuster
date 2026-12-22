"""Seed KJZZ programme history from Cadence. Default: read-only dry-run.

Merge The World, It's Been a Minute, Weekend Edition Sunday and Snap Judgment
under their latest names. Saturday stays separate. first_seen and last_seen
are observed Cadence bounds, not true broadcast start/end. NULL name bounds
mean the start or end is unproven near the inventory window edge.
--apply commits one transaction; repeating it unchanged affects zero rows.
"""

import argparse
import importlib.util
import json
import sqlite3
import sys
from collections import Counter
from contextlib import closing
from datetime import date
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
SCOPE = ["2020-01-01", "2026-12-21"]
WIDGET = "https://cadence.nprstations.org/api/cadence/widget/"
SNAP = "Snap Judgment"
OLD_SNAP = "Snap Judgement"
WORLD = "The World"
WORLD_NOTE = (
  "Station summary announced PRI drop 2020-01-01; Cadence feed kept PRI's The World "
  "until 2024-06-04, The World from 2024-06-05. Cadence wins."
)
MERGES = {
  WORLD: ("PRI's The World", WORLD),
  "It's Been a Minute/Wild Card": (
    "It's Been a Minute with Sam Sanders",
    "It's Been a Minute",
    "It's Been a Minute/Wild Card",
  ),
  "Weekend Edition Sunday": ("Weekend Edition", "Weekend Edition Sunday"),
  SNAP: (OLD_SNAP, SNAP),
}

TABLES = (
  """CREATE TABLE IF NOT EXISTS programmes(
  programme_id INTEGER PRIMARY KEY,
  canonical_title TEXT NOT NULL UNIQUE,
  first_seen TEXT,
  last_seen TEXT,
  status TEXT NOT NULL,
  description TEXT,
  url TEXT,
  notes TEXT
);""",
  """CREATE TABLE IF NOT EXISTS programme_names(
  programme_id INTEGER NOT NULL REFERENCES programmes(programme_id),
  true_title TEXT NOT NULL,
  file_title TEXT NOT NULL,
  kind TEXT NOT NULL,
  valid_from TEXT,
  valid_to TEXT,
  source_url TEXT NOT NULL DEFAULT '',
  PRIMARY KEY(programme_id, true_title)
);""",
)
ADD_LINK = "ALTER TABLE programme_titles ADD COLUMN programme_id INTEGER REFERENCES programmes(programme_id);"


class Programme(NamedTuple):
  canonical_title: str
  first_seen: str
  last_seen: str
  status: str
  description: str | None
  url: str | None
  notes: str | None


class Name(NamedTuple):
  canonical_title: str
  true_title: str
  file_title: str
  kind: str
  valid_from: str | None
  valid_to: str | None
  source_url: str


# Load the sibling's owner rule without relying on cwd or writing a bytecode cache.
def load_schedule():
  spec = importlib.util.spec_from_file_location(
    "cadence_schedule", HERE / "cadence_schedule.py"
  )
  if spec is None or spec.loader is None:
    raise ImportError("Cannot load cadence_schedule.py")
  module = importlib.util.module_from_spec(spec)
  sys.modules[spec.name] = module
  previous = sys.dont_write_bytecode
  try:
    sys.dont_write_bytecode = True
    spec.loader.exec_module(module)
  finally:
    sys.dont_write_bytecode = previous
  return module


# Scope fixes the evidence thresholds, so reject inventories from other windows.
def history(
  path: Path, dictionary: dict[str, str]
) -> tuple[list[Programme], list[Name]]:
  inventory = json.loads(path.read_text(encoding="utf-8"))
  titles = inventory["titles"]
  source = inventory.get("source") or WIDGET
  if inventory["scope"] != SCOPE or not isinstance(titles, dict) or len(titles) != 59:
    raise ValueError("Expected 59 Cadence titles for 2020-01-01 through 2026-12-21")
  merged = {title for chain in MERGES.values() for title in chain}
  if not merged <= titles.keys() or "Weekend Edition Saturday" not in titles:
    raise ValueError("Missing expected Cadence titles")
  if dictionary.keys() - titles.keys():
    raise ValueError(f"Unmapped dictionary titles: {dictionary.keys() - titles.keys()}")
  mechanical_file_title = load_schedule().mechanical_file_title
  programmes = []
  names = []
  for canonical in sorted((titles.keys() - merged) | MERGES.keys()):
    chain = MERGES.get(canonical, (canonical,))
    for title in chain:
      item = titles[title]
      first = date.fromisoformat(item["first"]).isoformat()
      last = date.fromisoformat(item["last"]).isoformat()
      if not SCOPE[0] <= first <= last <= SCOPE[1] or item["count"] < 1:
        raise ValueError(f"Invalid inventory bounds or count for {title}")
      filename = (
        SNAP
        if canonical == SNAP
        else dictionary.get(title, mechanical_file_title(title))
      )
      names.append(
        Name(
          canonical,
          title,
          filename,
          "cadence",
          None if first < "2020-02-01" else first,
          None if last > "2026-11-21" else last,
          source,
        )
      )
    start = min(titles[t]["first"] for t in chain)
    end = max(titles[t]["last"] for t in chain)
    if len(chain) == 1 and titles[canonical]["count"] == 1 and start == end:
      status = "one_off"
    else:
      status = "ended" if end < "2026-12-07" else "active"
    programmes.append(
      Programme(
        canonical,
        start,
        end,
        status,
        "Snap Judgment podcast (spelling corrected from Cadence Snap Judgement)"
        if canonical == SNAP
        else None,
        "https://snapjudgment.org/" if canonical == SNAP else None,
        WORLD_NOTE if canonical == WORLD else None,
      )
    )
  return programmes, names


# Resolve actual IDs after insertion: existing programmes need not have preview IDs.
def apply_seed(
  db: sqlite3.Connection,
  ddl: list[str],
  programmes: list[Programme],
  names: list[Name],
  inserts: list[tuple[str, str]],
) -> str:
  for statement in ddl:
    db.execute(statement)
  added = db.executemany(
    """
    INSERT OR IGNORE INTO programmes(
      canonical_title, first_seen, last_seen, status, description, url, notes
    ) VALUES (?, ?, ?, ?, ?, ?, ?)
  """,
    programmes,
  ).rowcount
  ids = dict(db.execute("SELECT canonical_title, programme_id FROM programmes"))
  rows = [(ids[n.canonical_title], *n[1:]) for n in names]
  named = db.executemany(
    """
    INSERT OR IGNORE INTO programme_names(
      programme_id, true_title, file_title, kind, valid_from, valid_to, source_url
    ) VALUES (?, ?, ?, ?, ?, ?, ?)
  """,
    rows,
  ).rowcount
  corrected = db.execute(
    """
    UPDATE programme_titles SET file_title = ?
    WHERE true_title = ? AND file_title = ?
  """,
    (SNAP, SNAP, OLD_SNAP),
  ).rowcount
  inserted = db.executemany(
    """
    INSERT INTO programme_titles(file_title, true_title, source, approved)
    VALUES (?, ?, 'seed', 0)
  """,
    inserts,
  ).rowcount
  linked = db.executemany(
    """
    UPDATE programme_titles SET programme_id = ?1
    WHERE true_title = ?2 AND programme_id IS NOT ?1
  """,
    (row[:2] for row in rows),
  ).rowcount
  return (
    f"Applied: programmes={added}, names={named}, corrections={corrected}, "
    f"inserts={inserted}, links={linked}, total changes={db.total_changes}"
  )


# Preview and apply derive their changes from one consistent dictionary snapshot.
def seed(db: sqlite3.Connection, inventory: Path, apply: bool) -> str:
  db.execute("PRAGMA foreign_keys = ON")
  db.execute("BEGIN IMMEDIATE" if apply else "BEGIN")
  columns = {row[1] for row in db.execute("PRAGMA table_info(programme_titles)")}
  if not {"file_title", "true_title", "source", "approved"} <= columns:
    raise ValueError("Missing programme_titles table or required columns")
  ddl = list(TABLES)
  if "programme_id" not in columns:
    ddl.append(ADD_LINK)
  dictionary = dict(db.execute("SELECT true_title, file_title FROM programme_titles"))
  programmes, names = history(inventory, dictionary)
  inserts = [
    (n.file_title, n.true_title)
    for n in names
    if n.true_title not in dictionary and n.true_title != OLD_SNAP
  ]
  if apply:
    return apply_seed(db, ddl, programmes, names, inserts)

  print(*ddl, sep="\n")
  print(f"{len(programmes)} programmes, {len(names)} names")
  print("Status:", dict(Counter(p.status for p in programmes)))
  print("Merged programmes and names:")
  for number, programme in enumerate(programmes, 1):
    if programme.canonical_title in MERGES:
      print((number, *programme))
      for name in names:
        if name.canonical_title == programme.canonical_title:
          print((number, *name[1:]))
  print("Dictionary corrections:")
  if dictionary.get(SNAP) == OLD_SNAP:
    print(f"{OLD_SNAP} <- {SNAP} becomes {SNAP} <- {SNAP}")
  print(f"Dictionary inserts ({len(inserts)}):")
  for filename, title in inserts:
    print(f"{filename} <- {title}")
  print("All programmes:")
  for number, programme in enumerate(programmes, 1):
    print((number, *programme))
  return "DRY-RUN: no writes made"


# Neither SQLite URI mode creates a missing database. Report success only after commit.
def main() -> int:
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument("--db", type=Path, default=HERE.parent / "kjzz.db")
  parser.add_argument(
    "--inventory", type=Path, default=HERE / "cadence-inventory-2020-2026.json"
  )
  parser.add_argument("--apply", action="store_true")
  args = parser.parse_args()
  try:
    mode = "rw" if args.apply else "ro"
    uri = args.db.resolve(strict=True).as_uri() + "?mode=" + mode
    with closing(sqlite3.connect(uri, uri=True)) as db, db:
      result = seed(db, args.inventory, args.apply)
  except (
    OSError,
    sqlite3.Error,
    KeyError,
    TypeError,
    ValueError,
    ImportError,
  ) as error:
    print(f"seed_programmes: {error}", file=sys.stderr)
    return 2
  print(result)
  return 0


if __name__ == "__main__":
  sys.exit(main())
