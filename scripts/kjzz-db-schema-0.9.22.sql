-- kjzz.db canonical schema (living file, tag-anchored naming)
-- Purpose: canonical schema of the live kjzz.db database.
-- Source of truth: live kjzz.db as of 2026-12-22 (owner decision).
-- schema_release: 0.9.22
-- schema_tag: 0.9.22
-- based_on_tag: 0.9.21
-- package_version_at_extract: 0.9.21
-- extracted: 2026-12-22
-- source_db: kjzz.db restored from backup/kjzz.db.bak-20261221 on 2026-12-22
-- divergence_note: fossil incident: previous extraction captured git-tracked fossil 2060ec00... (33MB, 1261 rows, schedule only). Corrected source is the restored backup bfc2bb77... (3175 rows), re-seeded 2026-12-22 with programme_titles (58 rows), programmes (54) and programme_names (59). Details in scripts/kjzz-db-schema.json.
CREATE TABLE statistics (
          week          INTEGER NOT NULL
        , day           TEXT    NOT NULL
        , title         TEXT    NOT NULL
        , top100tuples  TEXT
        , PRIMARY KEY (week, day, title)
        );
CREATE TABLE "schedule" (
	"start"	TEXT,
	"stop"	TEXT NOT NULL,
	"week"	INTEGER,
	"day"	TEXT NOT NULL,
	"title"	TEXT NOT NULL,
	"text"	TEXT,
	"model"	TEXT,
	"misInfo"	TEXT,
	PRIMARY KEY("start")
);
CREATE UNIQUE INDEX "IFK_ScheduleStartStop" ON "schedule" (
	"start",
	"stop"
);
CREATE INDEX "IFK_ScheduleWeekTitleDay" ON "schedule" (
	"week",
	"title",
	"day"
);
CREATE TABLE programme_titles(file_title TEXT PRIMARY KEY, true_title TEXT NOT NULL UNIQUE, source TEXT NOT NULL, approved INTEGER NOT NULL DEFAULT 0, programme_id INTEGER REFERENCES programmes(programme_id));
CREATE TABLE programmes(
  programme_id INTEGER PRIMARY KEY,
  canonical_title TEXT NOT NULL UNIQUE,
  first_seen TEXT,
  last_seen TEXT,
  status TEXT NOT NULL,
  description TEXT,
  url TEXT,
  notes TEXT
);
CREATE TABLE programme_names(
  programme_id INTEGER NOT NULL REFERENCES programmes(programme_id),
  true_title TEXT NOT NULL,
  file_title TEXT NOT NULL,
  kind TEXT NOT NULL,
  valid_from TEXT,
  valid_to TEXT,
  source_url TEXT NOT NULL DEFAULT '',
  PRIMARY KEY(programme_id, true_title)
);
-- Row count at extract is not recorded in this schema file: data is not versioned here. See rows_at_extract in scripts/kjzz-db-schema.json.
-- At release: stamp schema_release and schema_tag above, and add an uncommented PRAGMA user_version = <release-number>; statement to the frozen copy.
PRAGMA user_version = 22;
