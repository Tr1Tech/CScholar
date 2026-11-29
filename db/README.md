# Phase 2 — Database Setup (PostgreSQL + pgvector)

## ⚠️ Schema is locked — do not add tables

`db/schema.sql` is the **complete and frozen** definition of the CScholar
database (21 physical tables = 18 domain + 3 operational: `import_jobs`,
`thesis_reviews`, and `security_audit_log`). AI agents and contributors must
not change it:

- **Do not** add, rename, drop, or alter tables, columns, indexes, or
  constraints.
- **Do not** write migrations, `CREATE TABLE`, `ALTER TABLE`, `DROP TABLE`, or
  an ORM `create_all()`.
- **Do not** create "temporary", "helper", "cache", or "analytics" tables to
  work around a feature.
- Use the existing tables and columns. If state must be new, keep it on the
  client (for example `SharedPreferences`), or return an error to the user.
- If a task genuinely cannot be completed without a schema change, **stop and
  ask the project owner for explicit approval**. Never make the change
  yourself.

`security_audit_log` was the first owner-approved addition (2026-11-27) and is
append-only. The second is the per-account state approved 2026-11-29:
`saved_theses` and `thesis_views` move bookmarks and reading history from the
device to the account. The schema is re-locked after each addition; no other
table or column change is approved. Existing databases are brought forward with
`security_audit_log.sql` and `account_state.sql` respectively.

This folder contains the CScholar database schema, mock seed data, and the
Lab 5 logic (views, functions, procedure, triggers).

## Files
- `schema.sql` — tables + pgvector extension + indexes (CEIT-only scope, no colleges table), including the operational `import_jobs`/`security_audit_log` tables and the per-account `saved_theses`/`thesis_views`
- `security_audit_log.sql` — idempotent apply script for existing databases that predate the audit table
- `account_state.sql` — idempotent apply script for existing databases that predate the per-account bookmarks/history tables (owner-approved 2026-11-29)
- `bootstrap.sql` — real reference data (CEIT programs, academic years). Idempotent. Required before any thesis can be created.
- `import_template.csv` — column contract for the real-data import batches.
- `seed.sql` — FICTIONAL sample data (CEIT programs, AY 2025-2026, 3 sample theses). Not real CSU records. Development/demo only.
- `setup.md` — how to install & run PostgreSQL + pgvector, then apply this schema.
- `logic/cscholar_lab5_logic.sql` — views, PL/pgSQL, triggers (run last).

## Quick run (after Postgres + pgvector are ready)

From the **repo root**:

```bash
createdb cscholar
psql -U postgres -d cscholar -f db/schema.sql
psql -U postgres -d cscholar -f db/bootstrap.sql
psql -U postgres -d cscholar -f db/logic/cscholar_lab5_logic.sql
```

Then create the first administrator from `backend/` (the API cannot do this on an
empty database — registration always creates students):

```bash
cd backend
venv\Scripts\python scripts\bootstrap_admin.py
```

For a demo database only, `psql -U postgres -d cscholar -f db/seed.sql` adds
fictional theses on top. Never load `seed.sql` into a database that holds real
records.

Every object is created in the `ceit_repo` schema. A new `psql` session does not
inherit the script's `search_path`, so query with the prefix:

```bash
psql -U postgres -d cscholar -c "SELECT COUNT(*) FROM ceit_repo.theses;"
```

## Embedding dimension
`thesis_embeddings.embedding` is `vector(384)` to match Sentence Transformers
`all-MiniLM-L6-v2`. If you change the embedding model later, you MUST
recreate this column with the new dimension and re-embed all theses.
