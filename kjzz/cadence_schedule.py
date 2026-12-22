#!/usr/bin/env python3
"""Generate KJZZ schedule JSONs from the NPR Cadence API.

Standalone, stdlib only. Does not import KJZZ-db.py and does not touch
kjzz.sh, KJZZ-db.py, or any existing schedule file. Output format matches
the existing kjzz/KJZZ-schedule-*.json files exactly: outer keys are
chronological "HH:MM" start times, inner keys Mon..Sun in that order,
values are programme titles, UTF-8, json indent=2, no trailing newline.

Cadence API (probed live 2026-12-21):
  POST https://cadence.nprstations.org/api/cadence/widget/
    {channelId, startDate, endDate, from, size}
  -> {"total": <page count>, "episodes": [{"episode": {...}, ...}, ...]}
  episode: {episodeId, programName, start: {local, ...}, end: {local, ...}}
  "total" is the size of the returned page, not the grand total, so
  pagination stops when a page returns fewer than `size` episodes or
  zero episodes. startDate selects episodes starting on/after that
  local date; episodes starting before startDate (e.g. Sunday 23:00
  overnight into Monday) are excluded, so weeks are fetched with a
  one-day pad on both ends and clipped to the Monday..Sunday window.

Titles are file titles resolved via the SQLite programme_titles dictionary
(dict hit wins; else replace _-?:/"' with spaces and & with the word "and",
then collapse whitespace and strip ends; keep other punctuation).
No Jazz/Blues filtering (capture filters later).

Usage:
  cadence_schedule.py probe --date YYYY-MM-DD
  cadence_schedule.py week --date YYYY-MM-DD [--out-dir DIR] [--dict-db DB] [--prefix PREFIX]
  cadence_schedule.py generate --year YYYY [--out-dir DIR] [--dry-run]
  cadence_schedule.py verify --generated FILE --reference FILE
"""

import argparse
import json
import re
import sqlite3
import sys
import urllib.error
import urllib.request
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from pathlib import Path

CADENCE_URL = "https://cadence.nprstations.org/api/cadence/widget/"
CHANNEL_ID = "b414d536-4b9a-41a1-ba99-906353408f03"
PAGE_SIZE = 500
USER_AGENT = "BiasBuster-cadence-schedule/1.0"
# Weekday labels in output order; weekday() 0 == Monday.
DAY_LABELS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
# Existing files use exactly these 26 rows; ":30" rows appear only where
# an episode starts at :30 in the source week.
HOURLY_ROWS = [f"{h:02d}:00" for h in range(24)]
HALF_HOUR_CANDIDATES = [f"{h:02d}:30" for h in range(24)]


# One parsed Cadence episode: title is already whitespace-stripped,
# start/end are naive local datetimes taken from the API's local fields.
@dataclass(frozen=True, slots=True)
class Episode:
  title: str
  start: datetime
  end: datetime
  episode_id: str = ""


class CadenceError(Exception):
  """Raised when the Cadence API returns unusable data."""


class OffGridError(CadenceError):
  """Raised when an episode starts off the :00/:30 grid."""


# --- Title rule: true title -> file title ------------------------------
# Windows-only exclusions must fail validation, not silently change the title.
TITLE_REPLACEMENTS = dict.fromkeys("_-?:/\"'", " ") | {"&": " and "}
WINDOWS_ILLEGAL = set(r"*\<>|")
FORBIDDEN_CHARS = TITLE_REPLACEMENTS.keys() | WINDOWS_ILLEGAL


def mechanical_file_title(true_title: str) -> str:
  """Apply title substitutions, collapse whitespace and strip ends."""
  replaced = "".join(TITLE_REPLACEMENTS.get(ch, ch) for ch in true_title)
  return re.sub(r"\s+", " ", replaced).strip()


# Approved seed rows: (file_title, true_title), source='manual', approved=1.
_TITLE_SEEDS = (
  ("Wait Wait... Don t Tell Me!", "Wait Wait... Don't Tell Me!"),
  ("It s Been a Minute", "It's Been a Minute"),
  ("PRI s The World", "PRI's The World"),
  ("Snap Judgement", "Snap Judgment"),
  ("Left, Right and Center", "Left, Right & Center"),
  ("The New Yorker Radio Hour", "The New Yorker Radio Hour"),
  ("Q With Tom Power", "Q with Tom Power"),
  ("No Small Endaevor", "No Small Endeavor"),
)


class TitleResolver:
  """Threaded resolver: dict hit wins, else mechanical + insert + collect."""

  def __init__(self, conn) -> None:
    self._conn = conn
    self.new_rows: list[tuple[str, str]] = []
    self._cache: dict[str, str] = {}

  def resolve(self, true_title: str) -> str:
    if true_title in self._cache:
      return self._cache[true_title]
    row = self._conn.execute(
      "SELECT file_title FROM programme_titles WHERE true_title = ?", (true_title,)
    ).fetchone()
    file_title = row[0] if row is not None else mechanical_file_title(true_title)
    bad = sorted(FORBIDDEN_CHARS.intersection(file_title))
    if bad:
      raise CadenceError(
        f"forbidden char(s) {bad!r} survive in file title {file_title!r} "
        f"for true title {true_title!r}"
      )
    if row is None:
      self._conn.execute(
        "INSERT INTO programme_titles(file_title, true_title, source, approved) "
        "VALUES (?, ?, 'mechanical', 0)",
        (file_title, true_title),
      )
      self._conn.commit()
      self.new_rows.append((true_title, file_title))
    self._cache[true_title] = file_title
    return file_title


def open_title_dict(path) -> tuple:
  """Open dictionary DB, create table if missing, seed known rows. Returns (conn, resolver)."""
  conn = sqlite3.connect(str(path))
  try:
    conn.execute(
      "CREATE TABLE IF NOT EXISTS programme_titles("
      "file_title TEXT PRIMARY KEY, true_title TEXT NOT NULL UNIQUE, "
      "source TEXT NOT NULL, approved INTEGER NOT NULL DEFAULT 0)"
    )
    conn.executemany(
      "INSERT OR IGNORE INTO programme_titles(file_title, true_title, source, approved) "
      "VALUES (?, ?, 'manual', 1)",
      _TITLE_SEEDS,
    )
    conn.commit()
  except sqlite3.Error as err:
    conn.close()
    raise CadenceError(f"title dictionary unavailable at {path}: {err}") from err
  return conn, TitleResolver(conn)


def resolve_file_title(true_title: str, conn) -> str:
  """Resolve via an existing connection (thin wrapper over a fresh resolver)."""
  return TitleResolver(conn).resolve(true_title)


# --- Cadence API ------------------------------------------------------


def _parse_local(value: object, field: str) -> datetime:
  # Local fields are trusted as-is (America/Phoenix, no DST hand-math);
  # we only validate that they parse and drop tzinfo for comparison.
  if not isinstance(value, str) or not value.strip():
    raise CadenceError(f"missing {field}: {value!r}")
  try:
    parsed = datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
  except ValueError as err:
    raise CadenceError(f"unparsable {field}: {value!r}") from err
  return parsed.replace(tzinfo=None)


def _episode_from_item(item: object) -> Episode:
  # Live shape: {"episode": {...}, "programLink": ...}. Older/tutorial
  # shape: the episode dict itself. Accept both, fail loudly otherwise.
  if not isinstance(item, dict):
    raise CadenceError(f"episode item is not an object: {item!r}")
  ep = item.get("episode", item)
  if not isinstance(ep, dict):
    raise CadenceError(f"episode payload is not an object: {item!r}")
  title = ep.get("programName")
  if not isinstance(title, str) or not title.strip():
    raise CadenceError(f"missing programName: {ep!r}")
  start = ep.get("start")
  end = ep.get("end")
  if not isinstance(start, dict) or not isinstance(end, dict):
    raise CadenceError(f"missing start/end objects: {ep!r}")
  return Episode(
    title=title.strip(),
    start=_parse_local(start.get("local"), "start.local"),
    end=_parse_local(end.get("local"), "end.local"),
    episode_id=str(ep.get("episodeId") or ""),
  )


def fetch_episodes(start_date: date, end_date: date) -> list[Episode]:
  """Fetch all episodes for [start_date, end_date] via Cadence widget API."""
  episodes: list[Episode] = []
  offset = 0
  while True:
    payload = {
      "channelId": CHANNEL_ID,
      "startDate": f"{start_date.isoformat()}T00:00:00",
      "endDate": f"{end_date.isoformat()}T23:59:59",
      "from": offset,
      "size": PAGE_SIZE,
    }
    request = urllib.request.Request(
      CADENCE_URL,
      data=json.dumps(payload).encode("utf-8"),
      headers={"Content-Type": "application/json", "User-Agent": USER_AGENT},
      method="POST",
    )
    try:
      with urllib.request.urlopen(request, timeout=30) as response:
        body = response.read().decode("utf-8", "replace")
    except urllib.error.URLError as err:
      raise CadenceError(f"Cadence request failed: {err}") from err
    try:
      data = json.loads(body)
    except json.JSONDecodeError as err:
      raise CadenceError(f"Cadence response is not JSON: {body[:200]!r}") from err
    if not isinstance(data, dict) or not isinstance(data.get("episodes"), list):
      raise CadenceError(
        f"unexpected Cadence response shape: {list(data) if isinstance(data, dict) else type(data)}"
      )
    page = data["episodes"]
    episodes.extend(_episode_from_item(item) for item in page)
    # "total" is only the page size in the live API; stop on a short or
    # empty page instead of trusting it as a grand total.
    if len(page) < PAGE_SIZE:
      break
    offset += len(page)
  episodes.sort(key=lambda ep: (ep.start, ep.end, ep.title))
  return episodes


def fetch_week(monday: date) -> list[Episode]:
  """Episodes covering [monday 00:00, monday+7d 00:00) local time.

  Fetches Monday-1 .. Monday+7 (inclusive dates) because the API only
  returns episodes starting on/after startDate; the Sunday 23:00
  overnight episode into Monday would otherwise be missed. Episodes
  are then clipped by overlap with the week window.
  """
  episodes = fetch_episodes(monday - timedelta(days=1), monday + timedelta(days=7))
  week_start = datetime.combine(monday, time.min)
  week_end = week_start + timedelta(days=7)
  return [ep for ep in episodes if ep.start < week_end and ep.end > week_start]


# --- Week template ----------------------------------------------------


def find_off_grid(episodes: list[Episode]) -> list[Episode]:
  """Episodes starting at a minute other than :00/:30 (or with seconds)."""
  return [
    ep
    for ep in episodes
    if ep.start.minute not in (0, 30) or ep.start.second or ep.start.microsecond
  ]


def build_template(
  monday: date, episodes: list[Episode], resolver: TitleResolver | None = None
) -> dict[str, dict[str, str]]:
  """Build the Mon..Sun schedule dict for one week.

  Hourly rows 00:00..23:00 always; a ":30" row is included only when an
  episode starts at :30 on some day of this week. Each slot is filled
  with the episode covering that start time (forward-fill across gaps;
  overnight episodes are split by local date because every slot is
  keyed by its own calendar day).
  """
  off_grid = find_off_grid(episodes)
  if off_grid:
    lines = "\n".join(
      f"  {ep.start.isoformat()} {ep.title!r} episodeId={ep.episode_id or '?'}"
      for ep in off_grid
    )
    raise OffGridError(
      f"week of {monday.isoformat()} has {len(off_grid)} off-grid episode start(s):\n{lines}"
    )
  week_start = datetime.combine(monday, time.min)
  week_end = week_start + timedelta(days=7)
  half_rows = sorted(
    {
      ep.start.strftime("%H:%M")
      for ep in episodes
      if ep.start.minute == 30 and week_start <= ep.start < week_end
    }
  )
  # Rows in chronological order: sort by (hour, minute) numerically.
  row_keys = sorted(HOURLY_ROWS + half_rows, key=lambda k: (int(k[:2]), int(k[3:])))
  template: dict[str, dict[str, str]] = {}
  for row in row_keys:
    hour = int(row[:2])
    minute = int(row[3:])
    day_map: dict[str, str] = {}
    for weekday in range(7):
      slot = datetime.combine(monday + timedelta(days=weekday), time(hour, minute))
      title = ""
      for ep in episodes:
        if ep.start <= slot < ep.end:
          title = ep.title
          break
      if not title:
        # Forward-fill across a gap: last episode that ended at/before slot.
        ended = [ep for ep in episodes if ep.start <= slot and ep.end <= slot]
        if ended:
          title = ended[-1].title
      if not title:
        raise CadenceError(
          f"no episode covers {slot.isoformat()} in week of {monday.isoformat()}"
        )
      day_map[DAY_LABELS[weekday]] = (
        resolver.resolve(title)
        if resolver is not None
        else mechanical_file_title(title)
      )
    template[row] = day_map
  return template


def dump_schedule(template: dict[str, dict[str, str]]) -> str:
  """Canonical dump matching existing files byte-for-byte style."""
  return json.dumps(template, indent=2, ensure_ascii=False)


def week_mondays_in_year(year: int) -> list[date]:
  """Mondays of every week overlapping the calendar year, in order.

  Starts with the Monday of the week containing Jan 1 so the first
  generated file is always <year>0101, and ends with the last Monday
  whose week starts in the year (week fully/partially inside year).
  """
  jan1 = date(year, 1, 1)
  day = jan1 - timedelta(days=jan1.weekday())
  mondays = []
  # Stop when the week no longer overlaps the year: Monday on/after
  # Jan 1 of next year, not simply day.year == year (Dec 29-31 Mondays
  # belonging to next year's first week must be excluded, but the
  # week starting in late December is included).
  while day < date(year + 1, 1, 1):
    mondays.append(day)
    day += timedelta(days=7)
  return mondays


# --- Commands ---------------------------------------------------------


def cmd_probe(args: argparse.Namespace) -> int:
  _probe_conn, _probe_resolver = open_title_dict(args.dict_db)
  target = date.fromisoformat(args.date)
  monday = target - timedelta(days=target.weekday())
  raw_start = monday - timedelta(days=1)
  raw_end = monday + timedelta(days=7)
  raw = fetch_episodes(raw_start, raw_end)
  episodes = fetch_week(monday)
  off_grid = find_off_grid(episodes)
  week_start = datetime.combine(monday, time.min)
  week_end = week_start + timedelta(days=7)
  half_rows = sorted(
    {
      ep.start.strftime("%H:%M")
      for ep in episodes
      if ep.start.minute == 30 and week_start <= ep.start < week_end
    }
  )
  print(f"date:        {target.isoformat()} ({target.strftime('%a')})")
  print(
    f"week Mon:    {monday.isoformat()} .. {(monday + timedelta(days=6)).isoformat()}"
  )
  print(
    f"api window:  {raw_start.isoformat()} .. {raw_end.isoformat()} (1-day pad each end)"
  )
  print(f"raw count:   {len(raw)} episodes returned by API")
  print(f"week count:  {len(episodes)} episodes overlapping the week")
  if episodes:
    print(
      f"first:       {episodes[0].start.isoformat()} {episodes[0].title!r} -> {episodes[0].end.isoformat()}"
    )
    print(
      f"last:        {episodes[-1].start.isoformat()} {episodes[-1].title!r} -> {episodes[-1].end.isoformat()}"
    )
  print(
    f"half rows:   {half_rows} (plus hourly 00:00..23:00 -> {24 + len(half_rows)} outer keys)"
  )
  print(f"off-grid:    {len(off_grid)} episode(s)")
  for ep in off_grid:
    print(
      f"  OFF-GRID {ep.start.isoformat()} {ep.title!r} episodeId={ep.episode_id or '?'}"
    )
  titles = sorted({ep.title for ep in episodes})
  print(f"titles ({len(titles)}):")
  for title in titles:
    print(f"  {title} -> {_probe_resolver.resolve(title)}")
  if not off_grid:
    template = build_template(monday, episodes, _probe_resolver)
    print("template:    builds cleanly (no off-grid starts)")
    print(json.dumps(template, indent=2, ensure_ascii=False))
  else:
    print(
      "template:    NOT built - off-grid starts present (generate would fail this week)"
    )
  return 0


def cmd_generate(args: argparse.Namespace) -> int:
  out_dir = Path(args.out_dir) if args.out_dir else Path(__file__).resolve().parent
  mondays = week_mondays_in_year(args.year)
  if getattr(args, "cutoff_before", None):
    cutoff = date.fromisoformat(args.cutoff_before)
    mondays = [m for m in mondays if m < cutoff]
  dict_conn, resolver = open_title_dict(args.dict_db)
  emitted: list[Path] = []
  skipped_weeks: list[tuple[date, str]] = []
  previous: dict[str, dict[str, str]] | None = None
  first = True
  failures = 0
  for monday in mondays:
    try:
      episodes = fetch_week(monday)
      template = build_template(monday, episodes, resolver)
    except (CadenceError, OffGridError) as err:
      failures += 1
      skipped_weeks.append((monday, str(err)))
      print(f"FAIL week {monday.isoformat()}: {err}", file=sys.stderr)
      continue
    # Change-only emission: first week always emits <year>0101; later
    # weeks emit only when the normalized template differs from previous.
    if first:
      filename = f"KJZZ-schedule-{args.year}0101.json"
      should_emit = True
      first = False
    elif template != previous:
      filename = f"KJZZ-schedule-{monday.strftime('%Y%m%d')}.json"
      should_emit = True
    else:
      should_emit = False
    previous = template
    if should_emit:
      path = out_dir / filename
      emitted.append(path)
      if args.dry_run:
        print(f"would write {path}")
      else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(dump_schedule(template), encoding="utf-8")
        print(f"wrote {path}")
  print(
    f"year {args.year}: {len(emitted)} file(s){' (dry-run)' if args.dry_run else ''}, "
    f"{len(mondays) - failures - len(emitted)} unchanged week(s) skipped, "
    f"{failures} failed week(s)"
  )
  for path in emitted:
    print(f"  emitted: {path}")
  for monday, reason in skipped_weeks:
    print(f"  FAILED week {monday.isoformat()}: {reason.splitlines()[0]}")
  if resolver.new_rows:
    print(
      f"title dictionary: {len(resolver.new_rows)} new mechanical row(s) created (approved=0, approve in DB):"
    )
    for true_title, file_title in resolver.new_rows:
      print(f"  {true_title!r} -> {file_title!r}")
  dict_conn.close()
  return 1 if failures else 0


def _load_schedule(path: Path) -> tuple[dict, bytes]:
  raw = path.read_bytes()
  try:
    data = json.loads(raw.decode("utf-8"))
  except (UnicodeDecodeError, json.JSONDecodeError) as err:
    raise CadenceError(f"cannot parse {path}: {err}") from err
  return data, raw


def cmd_week(args: argparse.Namespace) -> int:
  """Write one Monday-based schedule and compare against any dated reference."""
  monday = args.date - timedelta(days=args.date.weekday())
  suffix = f"-{monday:%Y%m%d}.json"
  path = args.out_dir / (args.prefix + suffix)
  reference = args.out_dir / ("KJZZ-schedule" + suffix)
  if path.resolve() == reference.resolve():
    raise CadenceError("choose a prefix different from KJZZ-schedule")
  episodes = fetch_week(monday)
  conn, resolver = open_title_dict(args.dict_db)
  try:
    template = build_template(monday, episodes, resolver)
  finally:
    conn.close()
  args.out_dir.mkdir(parents=True, exist_ok=True)
  path.write_text(dump_schedule(template), encoding="utf-8", newline="\n")
  print(f"Monday {monday}: {len(episodes)} episodes, {len(template)} outer rows")
  print(f"wrote {path}")
  return _compare_schedules(path, reference) if reference.is_file() else 0


def cmd_verify(args: argparse.Namespace) -> int:
  return _compare_schedules(Path(args.generated), Path(args.reference))


def _compare_schedules(generated_path: Path, reference_path: Path) -> int:
  """Report byte, canonical and cell differences for both commands."""
  generated, gen_bytes = _load_schedule(generated_path)
  reference, ref_bytes = _load_schedule(reference_path)
  gen_dump = dump_schedule(generated).encode("utf-8")
  ref_dump = dump_schedule(reference).encode("utf-8")
  byte_identical = gen_bytes == ref_bytes
  canonical_identical = gen_dump == ref_dump
  print(f"generated:  {generated_path} ({len(gen_bytes)} bytes)")
  print(f"reference:  {reference_path} ({len(ref_bytes)} bytes)")
  print(f"byte-identical (raw file bytes): {'YES' if byte_identical else 'no'}")
  print(
    f"canonical dump identical (json indent=2): {'YES' if canonical_identical else 'no'}"
  )
  if not canonical_identical:
    print(
      "note: canonical dumps differ - see semantic diff below "
      "(includes formatting/order-only differences if any cell matches)"
    )
  # Semantic diff: walk rows/days in chronological + Mon..Sun order.
  semantic_diffs: list[str] = []
  gen_rows = list(generated.keys()) if isinstance(generated, dict) else []
  ref_rows = list(reference.keys()) if isinstance(reference, dict) else []
  if gen_rows != ref_rows:
    semantic_diffs.append(
      f"row keys differ:\n  generated: {gen_rows}\n  reference: {ref_rows}"
    )
  all_rows = sorted(
    set(gen_rows) | set(ref_rows),
    key=lambda k: (k.split(":")[0], k.split(":")[1]) if ":" in k else (k, ""),
  )
  title_diffs: list[tuple[str, str, object, object]] = []
  for row in all_rows:
    gen_day = generated.get(row, {}) if isinstance(generated, dict) else {}
    ref_day = reference.get(row, {}) if isinstance(reference, dict) else {}
    if not isinstance(gen_day, dict):
      gen_day = {}
    if not isinstance(ref_day, dict):
      ref_day = {}
    for label in DAY_LABELS:
      g = gen_day.get(label)
      r = ref_day.get(label)
      if g != r:
        title_diffs.append((row, label, g, r))
    extra_gen = [k for k in gen_day if k not in DAY_LABELS]
    extra_ref = [k for k in ref_day if k not in DAY_LABELS]
    if extra_gen or extra_ref:
      semantic_diffs.append(
        f"{row}: unexpected day keys generated={extra_gen} reference={extra_ref}"
      )
  print(f"semantic title diffs: {len(title_diffs)} cell(s)")
  for row, label, g, r in title_diffs:
    print(f"  {row} {label}: generated={g!r} reference={r!r}")
  for note in semantic_diffs:
    print(f"  {note}")
  if canonical_identical and not title_diffs and not semantic_diffs:
    print("result: IDENTICAL (parsed structure and canonical dump match)")
    return 0
  if title_diffs or semantic_diffs:
    print(
      "result: DIFFERENT - semantic/title diffs above are real content differences "
      "(manual-typo titles in existing files appear here; never hidden)"
    )
    return 1
  print(
    "result: DIFFERENT bytes/canonical form but same parsed titles "
    "(formatting or key-order only)"
  )
  return 1


def main(argv: list[str] | None = None) -> int:
  parser = argparse.ArgumentParser(
    description="Generate KJZZ schedule JSONs from the NPR Cadence API."
  )
  sub = parser.add_subparsers(dest="command", required=True)

  p_probe = sub.add_parser("probe", help="one week raw summary for --date")
  p_probe.add_argument("--date", required=True, help="YYYY-MM-DD (any day in the week)")
  p_probe.add_argument(
    "--dict-db", default="kjzz.db", help="title dictionary SQLite DB (default: kjzz.db)"
  )

  p_gen = sub.add_parser("generate", help="generate a full year, change-only emission")
  p_gen.add_argument("--year", required=True, type=int, help="calendar year, e.g. 2025")
  p_gen.add_argument(
    "--out-dir", default=None, help="output dir (default: kjzz/ next to this script)"
  )
  p_gen.add_argument(
    "--dry-run", action="store_true", help="print would-write paths, write nothing"
  )
  p_gen.add_argument(
    "--dict-db", default="kjzz.db", help="title dictionary SQLite DB (default: kjzz.db)"
  )
  p_gen.add_argument(
    "--cutoff-before",
    default=None,
    help="emit only weeks whose Monday is before this YYYY-MM-DD (exclusive); used for partial-year backfill",
  )

  p_week = sub.add_parser(
    "week", help="write one week and compare with dated reference"
  )
  p_week.add_argument(
    "--date", required=True, type=date.fromisoformat, metavar="YYYY-MM-DD"
  )
  p_week.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent)
  p_week.add_argument("--dict-db", default="kjzz.db")
  p_week.add_argument("--prefix", default="KJZZ-cadence")

  p_verify = sub.add_parser("verify", help="diff generated vs reference schedule")
  p_verify.add_argument("--generated", required=True, help="generated schedule JSON")
  p_verify.add_argument("--reference", required=True, help="reference schedule JSON")

  args = parser.parse_args(argv)
  try:
    if args.command == "probe":
      return cmd_probe(args)
    if args.command == "generate":
      return cmd_generate(args)
    if args.command == "week":
      return cmd_week(args)
    if args.command == "verify":
      return cmd_verify(args)
  except CadenceError as err:
    print(f"error: {err}", file=sys.stderr)
    return 2
  return 2


if __name__ == "__main__":
  sys.exit(main())
