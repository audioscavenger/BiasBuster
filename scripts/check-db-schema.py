#!/usr/bin/env python3
"""Verify a SQLite database matches a schema file (scripts/kjzz-db-schema.sql).

The schema file is a living, tag-anchored snapshot of the live kjzz.db
schema: header comment lines plus one CREATE statement per object. Frozen
copies (scripts/kjzz-db-schema-<version>.sql) share the same format and
the same checker.

Exit codes:
  0 - database matches the schema file.
  1 - mismatch (diff lines printed: missing/extra tables or indexes,
      CREATE sql differs, columns differ; user_version is still printed).
  2 - unreadable or missing file (database or schema).

Comparison is whitespace-normalized: runs of whitespace collapse to one
space, a trailing semicolon is stripped, and the comparison is
case-insensitive. Auto-indexes (sqlite_autoindex_*, sql is NULL) are
ignored - they reappear on execute and are not real schema. The live DB
also carries sqlite_stat1/sqlite_stat4 tables from ANALYZE; sqlite_%
tables are excluded from the comparison.

usage: check-db-schema.py [--db kjzz.db] [--schema scripts/kjzz-db-schema.sql]
"""

import argparse
import re
import sqlite3
import sys


def normalize_sql(sql):
  """Return sql with whitespace collapsed, trailing semicolon removed, lowercased."""
  return re.sub(r"\s+", " ", sql.strip()).rstrip(";").strip().lower()


def split_statements(text):
  """Split schema file text into non-comment statements.

  Comment lines (starting with --) are dropped first. Remaining text is
  split on semicolons; string literals containing semicolons would break
  this, which is acceptable for CREATE TABLE / CREATE INDEX schema files.
  """
  lines = [line for line in text.splitlines() if not line.lstrip().startswith("--")]
  return [stmt.strip() for stmt in "\n".join(lines).split(";") if stmt.strip()]


def classify_statement(stmt):
  """Return (kind, name, normalized_sql) for one CREATE statement.

  kind is 'table' or 'index'; name is the bare object name with quoting
  stripped. Returns None for statements that are not CREATE TABLE/INDEX,
  which the schema files never contain (PRAGMA lines are comments).
  """
  match = re.match(
    r"CREATE\s+(UNIQUE\s+)?(TABLE|INDEX)\s+(?:IF\s+NOT\s+EXISTS\s+)?\"?([^\s\"(]+)\"?",
    stmt,
    re.IGNORECASE,
  )
  if not match:
    return None
  return match.group(2).lower(), match.group(3), normalize_sql(stmt)


def parse_schema_file(path):
  """Parse the schema file into (tables, indexes) dicts keyed by bare name.

  Values are (normalized_sql, statement) tuples. Raises OSError or
  UnicodeDecodeError when the file cannot be read as UTF-8.
  """
  with open(path, encoding="utf-8") as handle:
    text = handle.read()
  tables, indexes = {}, {}
  for stmt in split_statements(text):
    classified = classify_statement(stmt)
    if classified is None:
      continue
    kind, name, norm = classified
    (tables if kind == "table" else indexes)[name] = (norm, stmt)
  return tables, indexes


def read_db_schema(db_path):
  """Open the database read-only and return its schema summary.

  Returns (tables, indexes, columns, user_version) where tables and
  indexes map bare names to normalized sql (auto-indexes with NULL sql
  skipped, sqlite_% tables skipped) and columns maps each table name to
  its ordered column names from PRAGMA table_info. Raises OSError or
  sqlite3.Error when the file is missing or not a readable database.
  """
  con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
  try:
    cur = con.cursor()
    cur.execute("PRAGMA user_version")
    user_version = cur.fetchone()[0]
    cur.execute("SELECT type, name, sql FROM sqlite_master")
    tables, indexes = {}, {}
    for typ, name, sql in cur.fetchall():
      if sql is None or name.startswith("sqlite_"):
        continue
      if typ == "table":
        tables[name] = normalize_sql(sql)
      elif typ == "index":
        indexes[name] = normalize_sql(sql)
    columns = {}
    for name in tables:
      cur.execute(f'PRAGMA table_info("{name}")')
      columns[name] = [row[1] for row in cur.fetchall()]
    return tables, indexes, columns, user_version
  finally:
    con.close()


def _split_top_level_commas(body):
  """Split a column-list body on commas at paren depth zero.

  Table-level constraints such as PRIMARY KEY (week, day) contain
  commas inside their own parentheses; a naive split on every comma
  would read those fragments as extra columns.
  """
  chunks, depth, current = [], 0, ""
  for char in body:
    if char == "(":
      depth += 1
    elif char == ")":
      depth -= 1
    if char == "," and depth == 0:
      chunks.append(current)
      current = ""
    else:
      current += char
  if current.strip():
    chunks.append(current)
  return chunks


def schema_columns(stmt):
  """Return ordered column names parsed from a CREATE TABLE statement.

  Used only when the database lacks the table, for a readable diff:
  picks first-token identifiers inside the column list, skipping
  separator commas and table-level constraints (PRIMARY KEY, UNIQUE,
  CHECK, FOREIGN KEY, CONSTRAINT).
  """
  match = re.search(r"\((.*)\)\s*$", stmt, re.DOTALL)
  if not match:
    return []
  names = []
  for chunk in _split_top_level_commas(match.group(1)):
    token = chunk.strip().split()[0].strip('"`[]') if chunk.strip() else ""
    if token and token.upper() not in (
      "PRIMARY",
      "UNIQUE",
      "CHECK",
      "FOREIGN",
      "CONSTRAINT",
    ):
      names.append(token)
  return names


def compare_objects(kind, schema_objs, db_objs, diffs):
  """Append diff lines for one object kind (tables or indexes).

  schema_objs maps names to (normalized_sql, statement) if from_file is
  True, else to normalized sql directly. db_objs maps names to normalized
  sql. Kind is 'table' or 'index' for the diff labels.
  """

  def norm_of(value):
    return value[0] if isinstance(value, tuple) else value

  def stmt_of(value):
    return value[1] if isinstance(value, tuple) else value

  for name in sorted(set(schema_objs) - set(db_objs)):
    diffs.append(f"missing {kind}: {name}")
    if kind == "table":
      diffs.append(f"  schema columns: {schema_columns(stmt_of(schema_objs[name]))}")
  for name in sorted(set(db_objs) - set(schema_objs)):
    diffs.append(f"extra {kind}: {name}")
  for name in sorted(set(schema_objs) & set(db_objs)):
    if norm_of(schema_objs[name]) != db_objs[name]:
      diffs.append(f"{kind} sql differs: {name}")
      diffs.append(f"  schema: {norm_of(schema_objs[name])}")
      diffs.append(f"  db:     {db_objs[name]}")


def compare_columns(schema_tables, db_columns, diffs):
  """Append diff lines when column lists differ for a table in both.

  Only the first differing position is reported per table. Schema column
  names come from parsing the CREATE TABLE statement; database column
  names come from PRAGMA table_info. Column-name matching is
  case-sensitive (sqlite identifiers preserve the declared case).
  """
  for name in sorted(set(schema_tables) & set(db_columns)):
    expected = schema_columns(schema_tables[name][1])
    actual = db_columns[name]
    if expected == actual:
      continue
    for pos, pair in enumerate(zip(expected, actual)):
      if pair[0] != pair[1]:
        diffs.append(f"table {name} column {pos}: schema {pair[0]!r} vs db {pair[1]!r}")
        break
    else:
      longer = "schema" if len(expected) > len(actual) else "db"
      diffs.append(
        f"table {name} column count differs: schema {len(expected)} vs db {len(actual)} ({longer} longer)"
      )


def main(argv=None):
  """Parse args, compare db against schema file, print diffs, return exit code."""
  parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
  parser.add_argument(
    "--db", default="kjzz.db", help="database file to check (default: kjzz.db)"
  )
  parser.add_argument(
    "--schema",
    default="scripts/kjzz-db-schema.sql",
    help="schema file to match (default: scripts/kjzz-db-schema.sql)",
  )
  args = parser.parse_args(argv)

  try:
    schema_tables, schema_indexes = parse_schema_file(args.schema)
  except (OSError, UnicodeDecodeError) as err:
    print(f"{args.schema}: {err}", file=sys.stderr)
    return 2
  try:
    db_tables, db_indexes, db_columns, user_version = read_db_schema(args.db)
  except (OSError, sqlite3.Error) as err:
    print(f"{args.db}: {err}", file=sys.stderr)
    return 2

  print(f"user_version: {user_version} (reported only - not part of the match)")

  diffs = []
  compare_objects("table", schema_tables, db_tables, diffs)
  compare_objects("index", schema_indexes, db_indexes, diffs)
  compare_columns(schema_tables, db_columns, diffs)

  if diffs:
    print(f"schema mismatch: {args.db} vs {args.schema}")
    for line in diffs:
      print(line)
    return 1
  print(f"OK: {args.db} matches {args.schema}")
  return 0


if __name__ == "__main__":
  sys.exit(main())
