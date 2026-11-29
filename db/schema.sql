-- =============================================================
-- CScholar — CEIT Thesis & Capstone Repository
-- Phase 2: Database schema (PostgreSQL + pgvector)
-- =============================================================
-- Scope: CEIT only (no colleges table). Limited academic year.
-- Embedding dimension = 384 (matches Sentence Transformers
--   all-MiniLM-L6-v2). If the model ever changes, this MUST change.
--
-- HOW TO RUN (once PostgreSQL + pgvector are installed):
--   psql -U postgres -d cscholar -f schema.sql
--   psql -U postgres -d cscholar -f seed.sql
-- =============================================================

-- 0. Create and point all objects at the ceit_repo schema.
CREATE SCHEMA IF NOT EXISTS ceit_repo;
SET search_path TO ceit_repo;

-- Enable the pgvector extension (must be installed in Postgres first)
CREATE EXTENSION IF NOT EXISTS vector;

-- 1. users -----------------------------------------------------
CREATE TABLE users (
    id           SERIAL PRIMARY KEY,
    username     VARCHAR(50) NOT NULL UNIQUE,
    email        VARCHAR(120) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role         VARCHAR(20) NOT NULL CHECK (role IN ('student', 'faculty', 'admin')),
    is_active    BOOLEAN NOT NULL DEFAULT TRUE,
    created_at   TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 2. programs (CEIT departments) -------------------------------
-- Colleges table intentionally removed: CEIT is the fixed scope.
CREATE TABLE programs (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(150) NOT NULL,
    code        VARCHAR(20) NOT NULL UNIQUE,
    description TEXT,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 3. academic_years -------------------------------------------
CREATE TABLE academic_years (
    id         SERIAL PRIMARY KEY,
    name       VARCHAR(20) NOT NULL UNIQUE,   -- e.g. '2025-2026'
    start_year INTEGER NOT NULL,
    end_year   INTEGER NOT NULL,
    is_active  BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 4. theses (main entity) -------------------------------------
CREATE TABLE theses (
    id               SERIAL PRIMARY KEY,
    title            VARCHAR(300) NOT NULL,
    abstract         TEXT NOT NULL,
    research_type    VARCHAR(20) NOT NULL CHECK (research_type IN ('Thesis', 'Capstone')),
    program_id       INTEGER NOT NULL REFERENCES programs(id) ON DELETE RESTRICT,
    academic_year_id INTEGER NOT NULL REFERENCES academic_years(id) ON DELETE RESTRICT,
    status           VARCHAR(20) NOT NULL DEFAULT 'draft'
                        CHECK (status IN ('draft', 'approved', 'published', 'archived')),
    creator_id       INTEGER REFERENCES users(id) ON DELETE SET NULL,
    approved_by      INTEGER REFERENCES users(id) ON DELETE SET NULL,
    approved_at      TIMESTAMP,
    review_notes     TEXT,
    created_at       TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMP NOT NULL DEFAULT NOW(),
    pdf_url          VARCHAR(500),
    accession_no     VARCHAR(50) UNIQUE   -- library accession number (nullable, real corpus)
);

-- 4b. thesis_reviews (audit trail) ----------------------------
-- One row per lifecycle decision. `theses.review_notes` keeps the latest
-- return note; this table keeps every decision, so re-approving cannot erase
-- why a study was previously returned.
CREATE TABLE thesis_reviews (
    id          SERIAL PRIMARY KEY,
    thesis_id   INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    reviewer_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    decision    VARCHAR(20) NOT NULL
                    CHECK (decision IN ('draft', 'approved', 'published', 'archived')),
    notes       TEXT,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_thesis_reviews_thesis
    ON thesis_reviews (thesis_id, created_at DESC);

-- 5. authors --------------------------------------------------
CREATE TABLE authors (
    id          SERIAL PRIMARY KEY,
    first_name  VARCHAR(80) NOT NULL,
    middle_name VARCHAR(80),
    last_name   VARCHAR(80) NOT NULL,
    email       VARCHAR(120),
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 6. thesis_authors (N:N) -------------------------------------
CREATE TABLE thesis_authors (
    thesis_id  INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    author_id  INTEGER NOT NULL REFERENCES authors(id) ON DELETE CASCADE,
    order_index INTEGER NOT NULL DEFAULT 1,
    PRIMARY KEY (thesis_id, author_id)
);

-- 7. advisers -------------------------------------------------
CREATE TABLE advisers (
    id          SERIAL PRIMARY KEY,
    first_name  VARCHAR(80) NOT NULL,
    middle_name VARCHAR(80),
    last_name   VARCHAR(80) NOT NULL,
    email       VARCHAR(120),
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 8. thesis_advisers (N:N) ------------------------------------
CREATE TABLE thesis_advisers (
    thesis_id  INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    adviser_id INTEGER NOT NULL REFERENCES advisers(id) ON DELETE CASCADE,
    PRIMARY KEY (thesis_id, adviser_id)
);

-- 9. categories -----------------------------------------------
CREATE TABLE categories (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 10. thesis_categories (N:N) ---------------------------------
CREATE TABLE thesis_categories (
    thesis_id   INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
    PRIMARY KEY (thesis_id, category_id)
);

-- 11. keywords ------------------------------------------------
CREATE TABLE keywords (
    id          SERIAL PRIMARY KEY,
    term        VARCHAR(100) NOT NULL UNIQUE,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 12. thesis_keywords (N:N) -----------------------------------
CREATE TABLE thesis_keywords (
    thesis_id  INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    keyword_id INTEGER NOT NULL REFERENCES keywords(id) ON DELETE CASCADE,
    PRIMARY KEY (thesis_id, keyword_id)
);

-- 13. thesis_files --------------------------------------------
-- Stores METADATA only. Large PDF binaries stay on disk/object storage.
CREATE TABLE thesis_files (
    id          SERIAL PRIMARY KEY,
    thesis_id   INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    filename    VARCHAR(255) NOT NULL,
    file_path   VARCHAR(512) NOT NULL,
    file_size   BIGINT,
    mime_type   VARCHAR(100),
    uploaded_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    uploaded_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 14. thesis_embeddings (pgvector) ----------------------------
-- One row per text chunk of a thesis. DIMENSION = 384.
CREATE TABLE thesis_embeddings (
    id          SERIAL PRIMARY KEY,
    thesis_id   INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    chunk_text  TEXT NOT NULL,
    embedding   vector(384),
    model_name  VARCHAR(100) NOT NULL,
    created_at  TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 15. search_logs ---------------------------------------------
CREATE TABLE search_logs (
    id           SERIAL PRIMARY KEY,
    user_id      INTEGER REFERENCES users(id) ON DELETE SET NULL,
    query        TEXT,
    filters      JSONB,            -- e.g. {"program_id":2,"year":2025}
    result_count INTEGER,
    created_at   TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 16. recommendation_logs -------------------------------------
CREATE TABLE recommendation_logs (
    id                    SERIAL PRIMARY KEY,
    user_id               INTEGER REFERENCES users(id) ON DELETE SET NULL,
    source_thesis_id      INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    recommended_thesis_id INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    similarity_score      REAL,
    created_at            TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 17. import_jobs (admin bulk import) --------------------------
-- A preview is stored here too: the CSV/PDF files live in a staging folder
-- until the admin confirms, then a background worker updates this row.
CREATE TABLE import_jobs (
    id             SERIAL PRIMARY KEY,
    status         VARCHAR(20) NOT NULL DEFAULT 'previewed'
                       CHECK (status IN ('previewed', 'queued', 'running',
                                         'completed', 'failed', 'cancelled')),
    created_by     INTEGER REFERENCES users(id) ON DELETE SET NULL,
    csv_filename   VARCHAR(255),
    total_rows     INTEGER NOT NULL DEFAULT 0,
    processed_rows INTEGER NOT NULL DEFAULT 0,
    created_count  INTEGER NOT NULL DEFAULT 0,
    updated_count  INTEGER NOT NULL DEFAULT 0,
    skipped_count  INTEGER NOT NULL DEFAULT 0,
    error_count    INTEGER NOT NULL DEFAULT 0,
    indexed_count  INTEGER NOT NULL DEFAULT 0,
    message        TEXT,
    rows           JSONB,
    created_at     TIMESTAMP NOT NULL DEFAULT NOW(),
    started_at     TIMESTAMP,
    finished_at    TIMESTAMP
);

CREATE INDEX idx_import_jobs_status ON import_jobs (status, created_at DESC);

-- 18. security_audit_log (operational) -------------------------
-- Append-only security trail. Thesis lifecycle decisions stay in
-- thesis_reviews; this table covers sign-ins, account changes, taxonomy
-- edits, imports, and other admin mutations that the domain tables do not
-- timestamp. entity_id is intentionally polymorphic WITHOUT a foreign key so
-- the audit row survives deletion of its target.
CREATE TABLE security_audit_log (
    id             BIGSERIAL PRIMARY KEY,
    actor_id       INTEGER REFERENCES users(id) ON DELETE SET NULL,
    actor_username VARCHAR(120),
    actor_role     VARCHAR(20),
    action         VARCHAR(50) NOT NULL,
    entity_type    VARCHAR(30),
    entity_id      INTEGER,
    summary        TEXT,
    details        JSONB,
    ip_address     VARCHAR(45),
    user_agent     VARCHAR(255),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_security_audit_created
    ON security_audit_log (created_at DESC);
CREATE INDEX idx_security_audit_actor
    ON security_audit_log (actor_id);
CREATE INDEX idx_security_audit_action
    ON security_audit_log (action, created_at DESC);

-- 19. saved_theses (per-account bookmarks) ----------------------
-- Owner-approved 2026-11-29. Bookmarks used to live in the browser/device
-- (SharedPreferences), so they did not follow the student to another machine.
-- One row per (student, study): saving is idempotent and unsaving deletes the
-- row. ON DELETE CASCADE means a purged study cannot strand a bookmark.
CREATE TABLE saved_theses (
    user_id   INTEGER NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
    thesis_id INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    saved_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, thesis_id)
);
CREATE INDEX idx_saved_theses_user
    ON saved_theses (user_id, saved_at DESC);

-- 20. thesis_views (per-account reading history) ----------------
-- Owner-approved 2026-11-29. Replacing the device-local reading history: one
-- row per (student, study), so reopening a study moves it to the front and
-- bumps view_count instead of appending a duplicate. `last_viewed_at` is what
-- the Library orders by and what the recommender reads as "your last action".
-- Scope is the account's own rows: there is deliberately no endpoint that
-- lists another student's history.
CREATE TABLE thesis_views (
    user_id         INTEGER NOT NULL REFERENCES users(id)  ON DELETE CASCADE,
    thesis_id       INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    view_count      INTEGER NOT NULL DEFAULT 1,
    first_viewed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_viewed_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, thesis_id)
);
CREATE INDEX idx_thesis_views_user
    ON thesis_views (user_id, last_viewed_at DESC);

-- ===================== INDEXES =====================
CREATE INDEX idx_theses_program       ON theses(program_id);
CREATE INDEX idx_theses_academic_year ON theses(academic_year_id);
CREATE INDEX idx_theses_status        ON theses(status);
CREATE INDEX idx_theses_creator       ON theses(creator_id);
CREATE INDEX idx_embeddings_thesis    ON thesis_embeddings(thesis_id);
-- Vector similarity index (HNSW). Exact scan also works for small data;
-- HNSW keeps it fast when more academic years are added later.
CREATE INDEX idx_embeddings_vec
    ON thesis_embeddings USING hnsw (embedding vector_cosine_ops);
