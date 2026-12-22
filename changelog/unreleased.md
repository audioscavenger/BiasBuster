---
title: Schema restored from backup
---

## App

### Fixes

- Restore `kjzz.db` from `backup/kjzz.db.bak-20261221`, replacing the git-tracked fossil database.

### Misc

- Re-seed `programme_titles`, `programmes`, and `programme_names` in the restored database (58 dictionary rows, 54 programmes, 59 names).
- Regenerate `scripts/kjzz-db-schema.sql` and `scripts/kjzz-db-schema.json` from the restored, re-seeded database.
- Delete the incorrect fossil-based `scripts/kjzz-db-schema-0.9.21.sql`.
