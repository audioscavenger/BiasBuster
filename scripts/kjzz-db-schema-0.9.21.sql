-- kjzz.db canonical schema (living file, tag-anchored naming)
-- Purpose: canonical schema of the live kjzz.db database.
-- Source of truth: live kjzz.db as of 2026-12-22 (owner decision).
-- schema_release: 0.9.21
-- schema_tag: 0.9.21
-- based_on_tag: 0.9.14
-- package_version_at_extract: 0.9.15
-- extracted: 2026-12-22
-- source_db: kjzz.db (live, owner-ruled truth)
-- divergence_note: backup/kjzz.db.bak-20261221 and KJZZ-db.py db_init differ from live kjzz.db (backup adds misInfo/statistics/indexes, 3175 rows; code claims indexes live DB lacks). Details in scripts/kjzz-db-schema.json.
CREATE TABLE schedule (
          start     TEXT    PRIMARY KEY
        , stop      TEXT    NOT NULL
        , week      INTEGER
        , day       TEXT    NOT NULL
        , title     TEXT    NOT NULL
        , text      TEXT
        , model     TEXT
        );
-- Row count at extract is not recorded in this schema file: data is not versioned here. See rows_at_extract in scripts/kjzz-db-schema.json.
-- At release: stamp schema_release and schema_tag above, and add an uncommented PRAGMA user_version = <release-number>; statement to the frozen copy.
PRAGMA user_version = 21;
