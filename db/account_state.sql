-- =============================================================
-- CScholar — apply the approved per-account student state
-- =============================================================
-- Run once on an existing database that predates the tables:
--
--   psql -U postgres -d cscholar -f db/account_state.sql
--
-- Idempotent. `schema.sql` already contains the same definitions for a fresh
-- install; this file only brings an existing database forward.
--
-- Owner approval: 2026-11-29. These two tables move bookmarks and reading
-- history from the device (SharedPreferences) to the account. No existing
-- table or column is altered. The schema is locked again after this addition.
-- =============================================================

SET search_path TO ceit_repo;

-- Bookmarks: one row per (student, study). Saving is idempotent; unsaving
-- deletes the row.
CREATE TABLE IF NOT EXISTS saved_theses (
    user_id   INTEGER NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
    thesis_id INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    saved_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, thesis_id)
);

CREATE INDEX IF NOT EXISTS idx_saved_theses_user
    ON saved_theses (user_id, saved_at DESC);

-- Reading history: one row per (student, study). Reopening moves the study to
-- the front and bumps view_count instead of appending a duplicate.
CREATE TABLE IF NOT EXISTS thesis_views (
    user_id         INTEGER NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
    thesis_id       INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    view_count      INTEGER NOT NULL DEFAULT 1,
    first_viewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_viewed_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, thesis_id)
);

CREATE INDEX IF NOT EXISTS idx_thesis_views_user
    ON thesis_views (user_id, last_viewed_at DESC);
