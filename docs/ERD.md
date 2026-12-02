# Entity-Relationship Diagram (ERD)

| Field | Value |
|---|---|
| Document | CScholar — Final ERD (CEIT Scope) |
| Version | 1.5 |
| Date | 2026-12-02 |
| Status | Approved; Mermaid reconciled with `db/schema.sql` |
| Source of truth | `db/schema.sql` (21 physical tables = 18 domain + 3 operational; 27 foreign keys) |
| Tool / notation | Crow's Foot, Mermaid `erDiagram` |

## ERD

```mermaid
erDiagram
    users {
        int          id            PK
        varchar_50   username      UK
        varchar_120  email         UK
        varchar_255  password_hash
        varchar_20   role
        boolean      is_active
        timestamp    created_at
        timestamp    updated_at
    }

    programs {
        int          id          PK
        varchar_150  name
        varchar_20   code        UK
        text         description
        timestamp    created_at
    }

    academic_years {
        int         id         PK
        varchar_20  name       UK
        int         start_year
        int         end_year
        boolean     is_active
        timestamp   created_at
    }

    theses {
        int          id               PK
        varchar_300  title
        text         abstract
        varchar_20   research_type
        int          program_id       FK
        int          academic_year_id FK
        varchar_20   status
        int          creator_id       FK
        int          approved_by      FK
        timestamp    approved_at
        text         review_notes
        timestamp    created_at
        timestamp    updated_at
        varchar_500  pdf_url
        varchar_50   accession_no     UK
    }

    authors {
        int          id          PK
        varchar_80   first_name
        varchar_80   middle_name
        varchar_80   last_name
        varchar_120  email
        timestamp    created_at
    }

    thesis_authors {
        int thesis_id  PK,FK
        int author_id  PK,FK
        int order_index
    }

    advisers {
        int          id          PK
        varchar_80   first_name
        varchar_80   middle_name
        varchar_80   last_name
        varchar_120  email
        timestamp    created_at
    }

    thesis_advisers {
        int thesis_id  PK,FK
        int adviser_id PK,FK
    }

    categories {
        int          id          PK
        varchar_100  name        UK
        text         description
        timestamp    created_at
    }

    thesis_categories {
        int thesis_id   PK,FK
        int category_id PK,FK
    }

    keywords {
        int          id         PK
        varchar_100  term       UK
        timestamp    created_at
    }

    thesis_keywords {
        int thesis_id  PK,FK
        int keyword_id PK,FK
    }

    thesis_files {
        int          id           PK
        int          thesis_id    FK
        varchar_255  filename
        varchar_512  file_path
        bigint       file_size
        varchar_100  mime_type
        int          uploaded_by  FK
        timestamp    uploaded_at
    }

    thesis_embeddings {
        int          id          PK
        int          thesis_id   FK
        text         chunk_text
        vector_384   embedding
        varchar_100  model_name
        timestamp    created_at
    }

    search_logs {
        int       id           PK
        int       user_id      FK
        text      query
        jsonb     filters
        int       result_count
        timestamp created_at
    }

    recommendation_logs {
        int     id                    PK
        int     user_id               FK
        int     source_thesis_id      FK
        int     recommended_thesis_id FK
        real    similarity_score
        timestamp created_at
    }

    saved_theses {
        int       user_id   PK, FK
        int       thesis_id PK, FK
        timestamp saved_at
    }

    thesis_views {
        int       user_id         PK, FK
        int       thesis_id       PK, FK
        int       view_count
        timestamp first_viewed_at
        timestamp last_viewed_at
    }

    thesis_reviews {
        int         id          PK
        int         thesis_id   FK
        int         reviewer_id FK
        varchar_20  decision
        text        notes
        timestamp   created_at
    }

    import_jobs {
        int          id             PK
        varchar_20   status
        int          created_by     FK
        varchar_255  csv_filename
        int          total_rows
        int          processed_rows
        int          created_count
        int          updated_count
        int          skipped_count
        int          error_count
        int          indexed_count
        text         message
        jsonb        rows
        timestamp    created_at
        timestamp    started_at
        timestamp    finished_at
    }

    security_audit_log {
        bigint       id             PK
        int          actor_id       FK
        varchar_120  actor_username
        varchar_20   actor_role
        varchar_50   action
        varchar_30   entity_type
        int          entity_id
        text         summary
        jsonb        details
        varchar_45   ip_address
        varchar_255  user_agent
        timestamptz  created_at
    }

    users            |o--o{ theses               : "creates"
    users            |o--o{ theses               : "approves"
    programs         ||--o{ theses               : "contains"
    academic_years   ||--o{ theses               : "covers"
    theses           ||--o{ thesis_authors       : "has"
    authors          ||--o{ thesis_authors       : "written by"
    theses           ||--o{ thesis_advisers      : "has"
    advisers         ||--o{ thesis_advisers      : "advised by"
    theses           ||--o{ thesis_categories    : "has"
    categories       ||--o{ thesis_categories    : "tagged"
    theses           ||--o{ thesis_keywords      : "has"
    keywords         ||--o{ thesis_keywords      : "described by"
    theses           ||--o{ thesis_files         : "has"
    users            |o--o{ thesis_files         : "uploads"
    theses           ||--o{ thesis_embeddings    : "has"
    users            |o--o{ search_logs          : "performs"
    users            ||--o{ saved_theses         : "bookmarks"
    theses           ||--o{ saved_theses         : "saved as"
    users            ||--o{ thesis_views         : "reads"
    theses           ||--o{ thesis_views         : "read as"
    users            |o--o{ recommendation_logs  : "receives"
    theses           ||--o{ recommendation_logs  : "source of"
    theses           ||--o{ recommendation_logs  : "recommended in"
    theses           ||--o{ thesis_reviews        : "audited by"
    users            |o--o{ thesis_reviews        : "reviews"
    users            |o--o{ import_jobs           : "starts"
    users            |o--o{ security_audit_log     : "acts as"
```

## Relationship summary (Crow's Foot)

| # | Parent | Cardinality | Child | Via FK | Notes |
|---|---|---|---|---|---|
| 1 | users | 0 : N | theses | creator_id | ON DELETE SET NULL, nullable |
| 2 | users | 0 : N | theses | approved_by | ON DELETE SET NULL, nullable |
| 3 | programs | 1 : N | theses | program_id | ON DELETE RESTRICT |
| 4 | academic_years | 1 : N | theses | academic_year_id | ON DELETE RESTRICT |
| 5 | theses | 1 : N | thesis_authors | thesis_id | ON DELETE CASCADE |
| 6 | authors | 1 : N | thesis_authors | author_id | ON DELETE CASCADE |
| 7 | theses | 1 : N | thesis_advisers | thesis_id | ON DELETE CASCADE |
| 8 | advisers | 1 : N | thesis_advisers | adviser_id | ON DELETE CASCADE |
| 9 | theses | 1 : N | thesis_categories | thesis_id | ON DELETE CASCADE |
| 10 | categories | 1 : N | thesis_categories | category_id | ON DELETE CASCADE |
| 11 | theses | 1 : N | thesis_keywords | thesis_id | ON DELETE CASCADE |
| 12 | keywords | 1 : N | thesis_keywords | keyword_id | ON DELETE CASCADE |
| 13 | theses | 1 : N | thesis_files | thesis_id | ON DELETE CASCADE |
| 14 | users | 0 : N | thesis_files | uploaded_by | ON DELETE SET NULL, nullable |
| 15 | theses | 1 : N | thesis_embeddings | thesis_id | ON DELETE CASCADE |
| 16 | users | 0 : N | search_logs | user_id | ON DELETE SET NULL, nullable |
| 17 | users | 0 : N | recommendation_logs | user_id | ON DELETE SET NULL, nullable |
| 18 | theses | 1 : N | recommendation_logs | source_thesis_id | ON DELETE CASCADE |
| 19 | theses | 1 : N | recommendation_logs | recommended_thesis_id | ON DELETE CASCADE |
| 20 | users | 1 : N | saved_theses | user_id | ON DELETE CASCADE |
| 21 | theses | 1 : N | saved_theses | thesis_id | ON DELETE CASCADE |
| 22 | users | 1 : N | thesis_views | user_id | ON DELETE CASCADE |
| 23 | theses | 1 : N | thesis_views | thesis_id | ON DELETE CASCADE |
| 24 | theses | 1 : N | thesis_reviews | thesis_id | ON DELETE CASCADE; operational |
| 25 | users | 0 : N | thesis_reviews | reviewer_id | ON DELETE SET NULL, nullable; operational |
| 26 | users | 0 : N | import_jobs | created_by | ON DELETE SET NULL, nullable; operational |
| 27 | users | 0 : N | security_audit_log | actor_id | ON DELETE SET NULL, nullable; operational |

Rows 1-23 are domain foreign keys; rows 24-27 are operational. `security_audit_log.entity_id` is deliberately **not** a foreign key, so an audit row survives deletion of the record it refers to.

In the Mermaid, a nullable foreign key is drawn `|o` (zero or one) on the parent side and a required one `||` (exactly one).

**Resolved many-to-many relationships (4):**

| Parent A | Junction table | Parent B | Junction payload |
|---|---|---|---|
| theses | thesis_authors | authors | order_index |
| theses | thesis_advisers | advisers | — |
| theses | thesis_categories | categories | — |
| theses | thesis_keywords | keywords | — |

## Operational tables (outside the domain model)

These three tables support system workflows. They are not domain entities and
are deliberately excluded from the domain-relation count, so the ERD stays a
model of the CEIT thesis corpus.

| Table | Purpose | Key / FKs | Retention |
|---|---|---|---|
| `thesis_reviews` | One row per lifecycle decision (draft/approved/published/archived) with the acting reviewer and any return note. Keeps history that `theses.review_notes` cannot, because that column stores only the latest note. | PK `id`; `thesis_id → theses` (CASCADE); `reviewer_id → users` (SET NULL) | Cascades with the study |
| `import_jobs` | Bulk-import job state: status, progress counters, per-row report (`rows` JSONB), creator, timestamps. The admin screen polls one row. | PK `id`; `created_by → users` (SET NULL) | Operational history; one batch at a time |
| `security_audit_log` | Append-only security trail: sign-ins, account changes, content/taxonomy mutations, imports, and backfill starts. `entity_id` is polymorphic and has no FK so an audit row survives deletion of its target. | PK `id`; `actor_id → users` (SET NULL) | Append-only; no update/delete endpoint |

## Statistics

- Domain entities: **18** (14 regular + 4 junction)
- Operational tables: **3** (`thesis_reviews`, `import_jobs`, `security_audit_log`)
- Total physical tables: **21** (18 domain + 3 operational)
- Foreign keys: **27** (23 domain + 4 operational)
- The FK count is larger than the table count because one table can reference several parents: `theses` alone carries 4 (`program_id`, `academic_year_id`, `creator_id`, `approved_by`) and `recommendation_logs` carries 3
- Unique constraints: 7 (domain only)
- CHECK constraints: 5 (3 domain + 2 operational)
- Indexes: 13 (8 domain + 5 operational)

## Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-10-09 | Final ERD released for Lab Activity 4; verified against `db/schema.sql` |
| 1.1 | 2026-11-19 | Added `theses.accession_no` (nullable UNIQUE) for library accession numbers |
| 1.2 | 2026-11-21 | Documented the two operational tables (`thesis_reviews`, `import_jobs`); totals now 18 physical = 16 domain + 2 operational |
| 1.3 | 2026-11-27 | Owner-approved `security_audit_log`; totals now 19 physical = 16 domain + 3 operational, 22 FKs |
| 1.4 | 2026-11-29 | Owner-approved per-account state (`saved_theses`, `thesis_views`); totals now 21 physical = 18 domain + 3 operational, 26 FKs |
| 1.5 | 2026-12-02 | Documentation-only reconciliation with `db/schema.sql`: added `theses.approved_by`, `approved_at`, `review_notes` and the `security_audit_log` entity to the Mermaid; relationship summary completed to 27 FKs (23 domain + 4 operational) — the only FK missing from the earlier count was `theses.approved_by`, which has been in the schema since 2026-11-13; nullable FKs drawn `\|o` instead of `\|\|` |
