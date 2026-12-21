# Research: Store Replacement for SQLite Prototype

**BUG-14** - Owner P5/P7: Design a non-SQLite database for projected word and statistics volume.

## Overview

The current `kjzz.db` SQLite prototype cannot carry the gigantic amount of words and statistics planned for BiasBuster. Planned queries include per-Segment/per-Chunk word stats, bias/misInfo surfaces, and dashboard rankings (most biased segments/reporters). This doc evaluates candidate stores suited to a single-operator setup (Windows workstation + VPS hosting) and recommends a replacement strategy.

---

## Current Schema (SQLite `kjzz.db`)

| Table | Key Columns | Purpose |
|---|---|---|
| `schedule` | `start PK`, `stop`, `week`, `Day`, `title`, `text`, `model`, `misInfo` | Chunk metadata + transcript text + misinformation flags |
| `statistics` | `PK(week, day, title)`, `top100tuples TEXT` | Precomputed top-100 word tuples per week/Day/title |

**Query shapes from code:**

- Per-Segment word stats: `genWordCloudDict["cleanWordsList"]` then `Counter(...).most_common(100)` (KJZZ-db.py:944)
- Per-Chunk word stats: word frequency lists from transcript text
- Bias/misInfo surfaces: `misInfo` JSON array e.g. `[0.7, 0.4, 0.4, 2.9]` - heat map values
- Dashboard rankings: `countByTitle`, `countByDay`, `countByYearByWeek` grouped queries
- Text retrieval: `SELECT text FROM schedule WHERE ...` (single-chunk lookups)

**Volume estimate:** ~260 chunks/week x ~80 weeks ~= 20,800 chunks. Each transcript ~20-40 KB. Total text ~400 MB-1 GB growing. Owner projects "gigantic amount of words and stats."

**SQLite limits relevant:** single-writer concurrency, practical ~1 TB production limit, FTS5 for search but not for aggregation/word-stat workloads.

Sources:
- SQLite FAQ: multiple readers, one writer; 281 TB theoretical max (https://sqlite.org/faq.html)
- SQLite in Production 2026: practical limit ~1 TB, single-writer WAL (https://sesamedisk.com/sqlite-in-production-2026-benchmarks-limits/)
- Consider SQLite: write throughput ~72K/sec for small blobs, read ~497K/sec (https://blog.wesleyac.com/posts/consider-sqlite)

---

## Candidate Evaluation

### 1. DuckDB + partitioned Parquet (RECOMMENDED)

**Strengths:**

- Embedded, zero-config, no server process. Backup = copy the `.duckdb` file or Parquet directory.
- Columnar vectorized execution: 10-100x faster than SQLite for aggregation queries (word freq, GROUP BY, rankings). Benchmarks: aggregation SQLite 20s vs DuckDB 0.5s on analytical scans.
- Native Parquet support with Hive partitioning on `(year, week, Day, title)` enables partition pruning - queries touching one week read only that week's files.
- **Zero-downtime migration:** DuckDB sqlite extension can `ATTACH 'kjzz.db' (TYPE sqlite)` to read existing tables directly. Query across both stores during transition. `COPY ... TO '*.parquet'` exports data.
- Appender API for bulk writes (~200K rows/sec with batch transactions); MVCC within single writer process; ACID transactions.
- Native Windows Python support (`import duckdb`); also runs on the VPS. S3/object-storage ready for Parquet.
- Local-first: single file or directory works offline; sync to VPS via file copy or object storage.

**Weaknesses:**

- Single writer process (only one process can write at a time) - fine for single operator. Multi-process write via Quack protocol is beta (DuckDB 1.5.2), expected stable in 2.0 fall 2026.
- Not built for high-concurrency multi-user web serving (not required here).
- No built-in full-text search equivalent to `tsquery`; use `LIKE`/`REGEXP` on Parquet columns, or attach Meilisearch later for search-as-you-type.
- Must manage Parquet file compaction/checkpointing for very large datasets.

**Migration path:** `INSTALL sqlite; LOAD sqlite; ATTACH 'kjzz.db' (TYPE sqlite);` then `CREATE TABLE ... AS SELECT * FROM sqlite.schedule` or `COPY sqlite.schedule TO 'schedule.parquet'`. Existing `schedule` and `statistics` tables map directly. Can keep SQLite as read-only archive while new imports write to DuckDB/Parquet.

**Ops burden (single operator):** Lowest. `con = duckdb.connect('kjzz.duckdb')` - no service, no ports, no Docker. On VPS: same file via mounted storage or S3.

**Fit for query shapes:**

| Query | DuckDB approach |
|---|---|
| Per-Segment word freq | Columnar scan + unnest/aggregate, vectorized, ms scale |
| Per-Chunk word stats | Read individual Parquet partition/file, filter by start time |
| Bias/misInfo surfaces | `SELECT week, Day, title, misInfo FROM read_parquet(...)` then JSON parse in Python |
| Dashboard rankings | `GROUP BY title, Day` with partition pruning; `ORDER BY count DESC` |
| Text search | `regexp_matches(text, ...)` or `LIKE`; optional Meilisearch sidecar later |

Sources:
- DuckDB SQLite extension docs: ATTACH, read/write, type mapping (https://duckdb.org/docs/2.0/core_extensions/sqlite)
- DuckDB concurrency: single process read-write, MVCC, Quack beta (https://duckdb.org/docs/1.5/connect/concurrency)
- DuckDB vs SQLite comparison: OLAP vs OLTP, columnar vs row (https://www.datacamp.com/blog/duckdb-vs-sqlite-complete-database-comparison)
- DuckDB enterprise analytics: <500 GB, <10 qps sweet spot; Parquet + object storage pattern (https://jacar.es/en/duckdb-in-enterprise-analytics-concrete-cases/)
- Local-first analytics with DuckDB + Parquet (https://hikmahtechnologies.com/blog/local-first-analytics-in-practice-duckdb-parquet/)
- Hive partitioning and filter pushdown (https://duckdb.org/docs/2.0/data/partitioning/hive_partitioning)
- DuckDB Appender API and bulk commit (https://duckdb.org/docs/1.5/data/appender)

---

### 2. PostgreSQL + pg_trgm/tsvector (RUNNER-UP)

**Strengths:**

- Full client/server RDBMS with MVCC: unlimited concurrent readers and writers.
- Native full-text search (`tsvector`/`tsquery`, GIN indexes, `ts_rank`) plus `pg_trgm` trigram similarity for fuzzy/typo-tolerant matching.
- Handles all query shapes: word aggregation via `GROUP BY`, bias scores, reporter rankings, text search.
- Runs on modest VPS (Docker, 1-2 GB RAM, $5-10/mo); Windows workstation via Docker Desktop or native EDB installer + Windows service.
- Streaming replication, backups (`pg_dump`), mature tooling.

**Weaknesses:**

- Operational overhead: server process, connection pooling, user/permission management, VACUUM/ANALYZE, backup strategy.
- On Windows workstation: Docker Desktop adds memory overhead; native installer runs as a Windows service but is another thing to patch/maintain.
- Network hop for every query (localhost ~1-3 ms vs embedded <0.1 ms).
- Migration cost: extract from SQLite, transform types (TEXT dates to TIMESTAMP, misInfo JSON to JSONB), create GIN indexes, import via `COPY`. More upfront work than DuckDB's direct SQLite attach.
- Search sync is transactional (good) but FTS ranking tuning and pg_trgm threshold tuning take iteration.

**Migration path:** `pg_dump` from SQLite via intermediate CSV or DuckDB SQLite scan -> PostgreSQL `COPY`. Schema mapping: `start TEXT` -> `TIMESTAMP`, `misInfo TEXT` -> `JSONB`, add `tsvector` generated column + GIN index for transcript search.

**Ops burden (single operator):** Medium. Docker Compose ~15 min first time; then `docker compose up -d`. Backups via `pg_dump` cron or volume snapshots. Manage connection limits and memory settings per VPS tier.

**When to prefer over DuckDB:** If BiasBuster becomes multi-user (web dashboard with concurrent writers), or if search-as-you-type with typo tolerance is a near-term product requirement, or if the owner already runs a Postgres VPS and wants one less datastore type.

Sources:
- PostgreSQL full-text search controls: to_tsvector, ts_rank, weights (https://www.postgresql.org/docs/current/textsearch-controls.html)
- pg_trgm and FTS combination patterns (https://ark.marianposaceanu.com/postgres-trigram-full-text-search)
- Postgres FTS vs dedicated search engines: when native is enough vs Meilisearch/Typesense (https://dev.to/libme/postgres-full-text-search-vs-meilisearch-vs-typesense-do-you-need-a-search-service-for-a-small-app-5hd2)
- PostgreSQL on VPS with Docker Compose (https://akashrajpurohit.com/blog/postgresql-on-vps-installation-configuration-security/)
- PostgreSQL local setup Windows/Docker (https://www.prisma.io/dataguide/postgresql/setting-up-a-local-postgresql-database)

---

### 3. Meilisearch / Typesense (search sidecar, NOT primary store)

**Strengths:**

- Typo tolerance, instant search, faceted filtering, relevance ranking out of the box.
- Single binary, easy self-host (Docker, systemd); Meilisearch MIT-licensed CE.
- Sub-millisecond search over transcript corpus.

**Weaknesses:**

- Document/search engine, not an analytics store. Does not do word-frequency aggregation, GROUP BY stats, or bias score computation. Cannot replace the database for the statistics/word-volume use case.
- Requires a sync pipeline from the primary store (outbox table + worker, or CDC). Eventual consistency; drift detection and periodic reindex needed.
- Another service to operate, monitor, back up, upgrade. Typesense keeps index in RAM (memory cost grows with corpus); Meilisearch is lighter on RAM but still a separate process.
- Migration cost: must define index schema, push all transcripts, build sync worker. Does not replace `schedule`/`statistics` tables.

**Ops burden:** Medium-High as an additional datastore. Reasonable only if search-as-you-type becomes a primary UI feature; then run it alongside DuckDB or Postgres.

Sources:
- Meilisearch self-hosting: single binary, 256 MB RAM, snapshots, systemd/Docker (https://www.meilisearch.com/docs/resources/self_hosting/overview)
- Meilisearch vs Postgres FTS comparison (https://www.meilisearch.com/comparisons/meilisearch-vs-postgresql)
- Postgres FTS vs Meilisearch vs Typesense: sync pipeline is the real cost (https://dev.to/libme/postgres-full-text-search-vs-meilisearch-vs-typesense-do-you-need-a-search-service-for-a-small-app-5hd2)
- Typesense Postgres migration guide: CDC/Debezium sync pattern (https://typesense.org/docs/guide/postgres-typesense-migration-fts.html)

---

### 4. SQLite + FTS5 hybrid (incremental, not a replacement)

**Strengths:**

- Keep existing schema and code; add FTS5 virtual table for transcript search.
- Zero migration; FTS5 supports BM25 ranking, snippets, contentless tables.

**Weaknesses:**

- Single-writer bottleneck and practical ~1 TB ceiling remain; does not address BUG-14's volume/analytics concern.
- FTS5 solves text search, not the word-statistics/aggregation/dashboard workload.
- Owner explicitly wants a non-SQLite store (BUG-14 P5/P7).

**Ops burden:** Low, but does not meet the requirement.

Sources:
- SQLite FTS5 and limits (https://www.sqlite.org/faq.html)
- SQLite internals: FTS5 inverted index, contentless tables (https://systeminternals.dev/sqlite/)

---

## Recommendation

**DuckDB + partitioned Parquet** is the best fit for BiasBuster's shape.

1. **Query performance:** Columnar vectorized execution is 10-100x faster than SQLite for the analytical workloads (per-Segment word frequency, per-Chunk stats, bias/misInfo surfaces, dashboard rankings).

2. **Volume growth:** Parquet scales from MB to 100+ GB on a single disk with out-of-core spill. Hive partitioning on `(year, week, Day, title)` gives partition pruning for weekly and per-show queries.

3. **Ops burden:** Zero-config embedded. No server, no ports, no Docker network. Backup is a file/directory copy. Fits the single-operator Windows workstation + VPS setup.

4. **Migration cost:** Near-zero. DuckDB's sqlite extension attaches the existing `kjzz.db` directly (`ATTACH 'kjzz.db' (TYPE sqlite)`), so migration can be incremental: read old data from SQLite, write new imports to DuckDB/Parquet, or `COPY` tables over. The `schedule` and `statistics` schema maps without redesign.

5. **Local-first/offline:** Single `.duckdb` file or Parquet directory works fully offline. Sync to VPS via file copy or S3.

6. **Future search:** If search-as-you-type with typo tolerance becomes a requirement, add Meilisearch as a sidecar index fed from DuckDB/Parquet. The analytics store and search engine stay separate.

## Runner-up

**PostgreSQL + pg_trgm/tsvector** - best if BiasBuster needs concurrent multi-user writes soon, or if the owner wants one mature server database with both analytics and full-text search. Higher ops burden (service, backups, tuning) and a real migration project from SQLite, but the most conventional choice.

---

## Branch & File

- Branch: `research/store-replacement` (throwaway, from `main`)
- File: `docs/research-store-replacement.md`
- No PR, no merge. Lead resolves after review.

---

## One-paragraph verdict

For BiasBuster's projected gigantic word/statistics volume and query shapes (per-Segment word freq, bias/misInfo surfaces, dashboard rankings), DuckDB + partitioned Parquet is the optimal replacement for the SQLite prototype. It delivers analytical-query performance orders of magnitude faster than SQLite, scales to hundreds of gigabytes on a single workstation with zero server overhead, and migrates from the existing `kjzz.db` with near-zero pain via the DuckDB sqlite extension (`ATTACH ... TYPE sqlite`). The embedded file-based model fits the single-operator Windows + VPS setup: no service to manage, backup is a file copy, and Hive partitioning on `(year, week, Day, title)` enables instant partition pruning for weekly and per-show queries. PostgreSQL + pg_trgm/tsvector is the capable runner-up if multi-user concurrency or integrated full-text search becomes a near-term requirement, but DuckDB wins on ops burden, local-first fit, and migration cost for this use case.
