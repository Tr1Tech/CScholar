# CScholar — Complete System Context for IMRAD and Chapters 1–5

| Field | Value |
|---|---|
| Snapshot date | 2026-11-29 (deployment verified) |
| Project | CScholar — CEIT Thesis and Capstone Repository |
| Institution | Caraga State University — Cabadbaran City (CSU Cabadbaran) |
| Scope | College of Engineering and Information Technology (CEIT) only |
| Purpose of this file | Single source of truth for writing the IMRAD paper and Chapters 1–5 |
| Verified against | Repository code, `db/schema.sql`, project docs, and the deployed Neon database + GitHub Pages/Render services on 2026-11-29 |
| Implementation status | **Frozen for the 2026-12-04 defense.** See §10 and `docs/freeze_20261129.md`. |

> **How to use this file.** Chapter-ready prose, exact numbers, tables, and
> crosswalks are below. Text in `[brackets]` is a placeholder you must fill in
> (names, dates, school year, survey results). Do not invent survey results —
> the questionnaire is prepared but no responses are recorded in the repository
> yet.

---

## 0. One-page brief

CScholar is a web and mobile repository for CEIT thesis and capstone projects.
It stores one bibliographic record per study (title, abstract, research type,
program, academic year, status, PDF, authors, advisers, categories, keywords)
and provides two retrieval modes:

1. **Keyword search** — literal, case-insensitive substring matching over title,
   abstract, keywords, author names, and adviser names, with filters for
   program, academic year, research type, and category.
2. **Semantic search** — meaning-based retrieval using 384-dimension sentence
   embeddings (`all-MiniLM-L6-v2`) and cosine similarity inside PostgreSQL with
   pgvector.

It also provides related-research recommendations, per-account saved studies,
role-based dashboards, a controlled publishing workflow
(`draft → approved → published → archived`), bulk CSV/PDF import, taxonomy and
user management, and an append-only security audit trail.

The current pilot corpus is **19 published CEIT capstone records** with PDFs and
**462 embedding chunks**. On ten labeled queries, semantic retrieval placed the
expected study in the top three **9/10** times versus **6/10** for keyword, with
MRR **0.85** versus **0.60**.

---

## 1. Chapter 1 — Introduction

### 1.1 Background of the Study

Every academic year, the College of Engineering and Information Technology
(CEIT) of Caraga State University – Cabadbaran City produces thesis and capstone
projects. These studies contain the college's accumulated research knowledge,
yet the completed works are typically kept as physical copies in the library or
scattered across office shelves, shared folders, and group chats. A student who
needs related literature usually knows the topic, not the exact title of the
study that addresses it.

This gap is both an access problem and a retrieval problem. Access is a problem
because there is no single, authoritative, searchable record of what the college
has produced. Retrieval is a problem because conventional keyword search depends
on literal word overlap: a student who types "detecting cars on the road" will
not match a title that says "Vehicle Detection Using YOLO V5," even though the
study is exactly what the student needs. Browsing shelves or folders does not
scale as the collection grows.

Advances in natural language processing have made meaning-based retrieval
practical on ordinary hardware. Sentence-embedding models convert a piece of
text into a dense numeric vector so that texts with similar meaning land near
each other in vector space. PostgreSQL, through the pgvector extension, can
store and rank those vectors beside ordinary relational data. This means a
small institution can add semantic search to an existing relational repository
without adopting a separate search cluster or a generative AI service.

CScholar was developed to apply that capability to the CEIT context. It combines
a normalized relational catalog with a role-aware publishing workflow and two
search modes. It is deliberately scoped to one college, one corpus, and one
active academic year at a time, so that the system remains explainable,
maintainable, and defensible at pilot scale.

### 1.2 Statement of the Problem

The study addresses the general problem:

> How can a centralized, role-aware, and meaning-aware repository improve the
> discovery and management of CEIT thesis and capstone projects?

Specifically:

1. How are CEIT thesis and capstone records currently stored, described, and
   retrieved, and what difficulties do students, faculty, and staff encounter
   with the current practice?
2. What system architecture, data model, and role-based workflow are appropriate
   for a CEIT-only thesis and capstone repository?
3. How can sentence-embedding semantic search be integrated with conventional
   keyword search and metadata filters in one repository?
4. How effective is semantic retrieval compared with keyword retrieval in terms
   of hit rate and mean reciprocal rank on a labeled query set?
5. How acceptable is the developed system to students, faculty, administrative
   staff, and IT experts in terms of functional suitability, usability,
   reliability, performance efficiency, security, portability, and overall
   satisfaction?

### 1.3 Objectives of the Study

**General objective**

> To design, develop, and evaluate a web- and mobile-based thesis and capstone
> repository for CEIT that centralizes records, enforces a controlled publishing
> workflow, and supports both keyword and sentence-embedding semantic retrieval.

**Specific objectives**

1. To design a normalized relational database for CEIT studies, authors,
   advisers, categories, keywords, files, embeddings, search logs, and
   recommendation logs.
2. To develop a role-based system for students, faculty, and administrators,
   with authentication, account activation, and access control enforced by the
   server.
3. To implement a thesis/capstone management workflow covering creation,
   review, approval, publication, archiving, and restoration.
4. To implement keyword search with metadata filters and semantic search over
   full-text chunks using `all-MiniLM-L6-v2` embeddings and pgvector cosine
   similarity.
5. To implement content-based related-research recommendations and a
   student-facing recommendation feed anchored on the last viewed or saved
   study.
6. To implement administrative tools for bulk import, taxonomy management, user
   management, activity monitoring, analytics, and security auditing.
7. To evaluate retrieval effectiveness using hit@k and mean reciprocal rank on
   a labeled query set.
8. To evaluate system acceptability using an ISO/IEC 25010-based questionnaire
   administered to students, faculty, administrative staff, and IT experts.

### 1.4 Conceptual Framework

The study follows a straightforward **Input–Process–Output (IPO)** model.

| Layer | Components |
|---|---|
| **Input** | Thesis/capstone metadata (CSV or form), PDF manuscripts, user accounts and roles, search queries, filters, review decisions |
| **Process** | Authentication and role checks; validation; CRUD and lifecycle transitions; PDF storage and OCR; text chunking; sentence embedding; cosine ranking; recommendation ranking; logging and auditing; dashboard aggregation |
| **Output** | Search results (keyword or semantic), thesis detail and PDF, related research, recommendations, saved list, dashboards, analytics, audit trail, import report |
| **Feedback** | `search_logs`, `recommendation_logs`, `thesis_reviews`, `security_audit_log`, `import_jobs`, user evaluation results |

A **design-and-development + descriptive-evaluative** logic connects the
framework: requirements and literature inform the design; the design is built
and tested; retrieval and acceptability are measured; results feed
recommendations.

### 1.5 Scope and Delimitation

**In scope**

- One college: CEIT, CSU Cabadbaran City.
- Three programs: BS Information Technology (BSIT), BS Electrical Engineering
  (BSEE), BS Computer Engineering (BSCpE).
- Thesis and capstone records with title, abstract, research type, program,
  academic year, status, PDF, authors, advisers, categories, and keywords.
- Three roles: student (read-only corpus), faculty (create/edit own drafts,
  view advisees), admin (review, publish, archive, manage taxonomy and users).
- Keyword and semantic search; related research; recommendations; saved studies
  and reading history stored on the account.
- A pilot corpus of 19 published records with PDFs and 462 embedding chunks.
- Web and mobile clients from one Flutter codebase.
- Free-tier deployment: Render (API), Neon (PostgreSQL + object storage),
  GitHub Pages (web client).

**Out of scope / delimited**

- Other colleges or a university-wide multi-college model.
- Full library production catalog and accession-number assignment.
- Generative AI, chatbots, automatic abstract or citation generation.
- Plagiarism detection and embedding-based near-duplicate detection (planned
  for the capstone phase).
- Learned user-interest profiles; recommendations are content similarity based
  on one anchor study, not a trained model of the user.
- Scholar profiles with bios, photos, citation counts, or h-index.
- People/adviser directory pages and semantic search inside the faculty/admin
  shells (planned for the capstone phase).
- Scheduled cleanup of abandoned bulk-import staging folders.

### 1.6 Significance of the Study

| Beneficiary | Significance |
|---|---|
| **Students** | Find related literature by meaning rather than exact wording; open abstracts and PDFs; save studies for later; receive related-research suggestions anchored on their last action. |
| **Faculty** | See the studies they advise and the students they supervise; submit and edit drafts; monitor advising load and research distribution through analytics. |
| **CEIT administration and library staff** | Maintain one authoritative catalog; review and publish records; import batches; manage programs, academic years, categories, and users; monitor searches and security events. |
| **CEIT as an institution** | Preserves and exposes its research output; reduces duplicated studies; supports accreditation and research reporting. |
| **Future researchers** | Provides a replicable design for low-cost semantic repositories in small institutions and a baseline evaluation method (hit@k, MRR). |
| **IT students and developers** | Demonstrates an end-to-end stack that combines Flutter, FastAPI, PostgreSQL, pgvector, and sentence embeddings without proprietary services. |

### 1.7 Definition of Terms

| Term | Operational definition in this study |
|---|---|
| **Repository** | A searchable, role-aware catalog of thesis and capstone records and their PDF files. |
| **Thesis / Capstone** | The two values of `theses.research_type`; the current pilot corpus contains 19 capstones. |
| **Metadata** | Title, abstract, research type, program, academic year, authors, advisers, categories, keywords, status, PDF location, accession number. |
| **Keyword search** | Case-insensitive substring (`ILIKE`) matching over title, abstract, keywords, author names, and adviser names, combined with filters. |
| **Semantic search** | Retrieval by vector similarity: the query and each text chunk are embedded into 384-dimensional vectors and ranked by cosine similarity. |
| **Embedding** | A dense numeric vector representing the meaning of a text span. |
| **Chunk** | An overlapping word window of a study's title, abstract, and PDF text; one chunk produces one `thesis_embeddings` row. |
| **Cosine similarity** | A similarity measure between two vectors, computed as `1 - cosine distance` in pgvector. |
| **pgvector** | A PostgreSQL extension that stores vectors and supports nearest-neighbor indexes and distance operators. |
| **Recommendation / related research** | A ranked list of published studies nearest to a source study or query in embedding space. |
| **Lifecycle** | The controlled status sequence `draft → approved → published → archived`, with defined reversals. |
| **RBAC** | Role-based access control: student, faculty, admin. |
| **Audit trail** | Append-only records of security-relevant actions (`security_audit_log`) and lifecycle decisions (`thesis_reviews`). |
| **Hit@k** | The proportion of queries whose expected study appears in the top *k* results. |
| **MRR** | Mean reciprocal rank: the average of `1 / rank` of the first correct result. |

---

## 2. Chapter 2 — Review of Related Literature

> This chapter gives the thematic structure and defensible synthesis. The
> references at the end are real, well-known works; verify the edition, page
> range, and DOI against your library before final submission.

### 2.1 Institutional Repositories and Digital Libraries

An institutional repository is a managed collection of an institution's
intellectual output, with metadata that supports discovery, preservation, and
reporting. The literature consistently identifies metadata quality and
searchability as the difference between a file archive and a usable repository.
A folder of PDFs is not a repository because it lacks structured description,
authority control, access rules, and a retrieval layer.

CScholar follows this principle: the PDF is one attribute of a record, not the
record itself. The relational catalog is the source of truth, and the PDF is
served from a protected endpoint. This aligns with repository practice in which
descriptive metadata (title, creator, date, type, subject) is what makes items
findable and citable.

**Implication for the study:** the problem is not merely storage; it is
description plus retrieval. A repository that only stores files reproduces the
shelf problem in digital form.

### 2.2 Keyword Retrieval and Its Limits

Classical information retrieval ranks documents by term overlap, often using
TF-IDF or BM25. These methods are transparent, fast, and strong when the query
and the document share vocabulary. They fail under vocabulary mismatch: synonyms,
paraphrase, abbreviations, and different levels of specificity. A literal
substring search is an even stricter case, because it requires one contiguous
phrase rather than independent term matches.

The pilot evaluation in this study demonstrates the practical consequence:
keyword mode returned nothing for paraphrases such as "vacation leave" (the
study says "employees leave") and "detecting cars on the road" (the study says
"vehicle detection"). Keyword mode remained superior for person names such as an
adviser surname, where exact string matching is the correct behavior.

**Implication for the study:** keyword and semantic retrieval are complementary,
not mutually exclusive. The system should expose both and let the user choose.

### 2.3 Transformer-Based Sentence Embeddings

The transformer architecture replaced recurrent networks as the dominant
sequence model because self-attention captures long-range dependencies without
sequential recurrence. Bidirectional encoder models such as BERT produce
contextual token representations. Sentence-BERT showed that siamese or triplet
network training can turn such encoders into efficient sentence-level embedding
models, so that semantic similarity becomes a vector comparison rather than a
pairwise cross-encoder inference.

`all-MiniLM-L6-v2` is a small, widely used sentence-transformer: six transformer
layers, a 384-dimensional output, and a maximum input of roughly 256 word pieces.
Its size makes CPU inference practical, which matters for a free-tier deployment
and for a college that cannot dedicate a GPU. The trade-off is that long
manuscripts must be chunked, because the model truncates beyond its token limit.

**Implication for the study:** a small sentence encoder plus chunking is a
defensible design for low-resource semantic search. It is not a generative
model, and the study must describe it precisely as sentence-embedding semantic
retrieval.

### 2.4 Vector Search in Relational Databases

Approximate nearest-neighbor (ANN) indexes make vector search scalable. HNSW
(Hierarchical Navigable Small World) graphs are a common choice because they
offer strong recall with low latency. pgvector brings vector storage, cosine,
inner-product, and Euclidean operators, and HNSW indexes into PostgreSQL. This
lets an application keep relational integrity, transactions, and vector search
in one database.

For a small corpus, an exact scan is already fast; the HNSW index matters as the
collection grows. CScholar uses an HNSW index with `vector_cosine_ops` and sets
`hnsw.ef_search = 100` per search session.

**Implication for the study:** the architecture avoids a second infrastructure
component. The same PostgreSQL instance enforces foreign keys and ranks
embeddings, which simplifies deployment, backup, and consistency.

### 2.5 Content-Based Recommendation

Recommender systems are commonly classified as collaborative, content-based, or
hybrid. Collaborative filtering needs a dense history of user–item interactions.
A new repository with few users and few items cannot support it. Content-based
recommendation compares item representations and is therefore appropriate at
cold start.

CScholar's recommendation is content-based: it takes the lead embedding chunk of
a source study (the last study the student viewed or saved) and returns the
nearest published studies, excluding the source. It logs impressions to
`recommendation_logs`. It does not learn a user profile and does not claim to.
This is an honest, explainable design that matches the available data.

**Implication for the study:** personalization here means "seeded by the last
action," not "trained on behavior." The manuscript must use that distinction.

### 2.6 Workflow, Roles, and Trust in Institutional Systems

A repository used by an academic institution needs more than search. It needs
authority: who may add records, who may publish, and how a decision can be
audited. Role-based access control limits what each account can do, and a
lifecycle prevents unreviewed drafts from appearing publicly. Review history
supports accountability when a record is returned, re-approved, or archived.

Security practice for such systems includes password hashing, short-lived signed
tokens, server-side role checks on every request, account deactivation, protected
file delivery, and an audit log. These controls support both data privacy and
institutional trust.

**Implication for the study:** the contribution is not search alone; it is search
inside a governed repository. The workflow and audit trail are part of the
system's value.

### 2.7 Usability and Software Quality Evaluation

ISO/IEC 25010 defines software product quality characteristics, including
functional suitability, performance efficiency, compatibility, usability,
reliability, security, maintainability, and portability. Evaluating a system
against these characteristics gives a structured view of acceptability rather
than a single satisfaction score.

For usability specifically, the literature distinguishes effectiveness,
efficiency, and satisfaction. A repository can be functionally correct yet fail
if users cannot find the search box, understand the difference between keyword
and semantic modes, or recover from an error. Mixed-method evaluation —
task-based observation plus a Likert questionnaire plus open-ended items —
captures both measured performance and perceived quality.

**Implication for the study:** evaluate retrieval with objective metrics and
evaluate the system with an ISO 25010-based instrument. Report them separately
and triangulate.

### 2.8 Synthesis and Research Gap

The literature supports four conclusions that shape this study:

1. Structured metadata is necessary for a repository to be discoverable.
2. Keyword retrieval is fast and precise for exact terms but brittle under
   paraphrase.
3. Small sentence embeddings plus a vector-enabled relational database make
   semantic retrieval feasible without a GPU or a separate search cluster.
4. Institutional adoption depends on governance (roles, review, audit) and
   usability, not only on retrieval quality.

The gap is contextual: there is little documented work on a low-cost,
single-college, CEIT-scoped repository that combines a normalized relational
catalog, a controlled publishing workflow, and sentence-embedding semantic
search, evaluated on a real local corpus. CScholar addresses that gap at pilot
scale.

### 2.9 Suggested References

- Reimers, N., & Gurevych, I. (2019). *Sentence-BERT: Sentence Embeddings using
  Siamese BERT-Networks.* EMNLP-IJCNLP.
- Vaswani, A., et al. (2017). *Attention Is All You Need.* NeurIPS.
- Devlin, J., et al. (2019). *BERT: Pre-training of Deep Bidirectional
  Transformers for Language Understanding.* NAACL.
- Manning, C. D., Raghavan, P., & Schütze, H. (2008). *Introduction to
  Information Retrieval.* Cambridge University Press.
- Jurafsky, D., & Martin, J. H. *Speech and Language Processing* (3rd ed. draft).
- Malkov, Y. A., & Yashunin, D. A. (2020). *Efficient and Robust Approximate
  Nearest Neighbor Search Using Hierarchical Navigable Small World Graphs.*
  IEEE TPAMI.
- Ricci, F., Rokach, L., & Shapira, B. (Eds.). (2022). *Recommender Systems
  Handbook* (3rd ed.). Springer.
- Hevner, A. R., March, S. T., Park, J., & Ram, S. (2004). *Design Science in
  Information Systems Research.* MIS Quarterly.
- Peffers, K., et al. (2007). *A Design Science Research Methodology for
  Information Systems Research.* Journal of MIS.
- ISO/IEC 25010. *Systems and software Quality Requirements and Evaluation
  (SQuaRE) — Product quality model.*
- Nielsen, J. (2012). *Usability 101: Introduction to Usability.*
- Creswell, J. W., & Creswell, J. D. (2018). *Research Design: Qualitative,
  Quantitative, and Mixed Methods Approaches.* SAGE.
- Pressman, R. S., & Maxim, B. R. (2020). *Software Engineering: A
  Practitioner's Approach.* McGraw-Hill.
- Likert, R. (1932). *A Technique for the Measurement of Attitudes.* Archives of
  Psychology.
- Cronbach, L. J. (1951). *Coefficient Alpha and the Internal Structure of
  Tests.* Psychometrika.
- Republic Act No. 10173. *Data Privacy Act of 2012.*
- PostgreSQL Global Development Group. *PostgreSQL Documentation.*
- pgvector project documentation.

---

## 3. Chapter 3 — Methodology

### 3.1 Research Design

The study uses **design and development research** with a **descriptive-
evaluative** component. Design and development research is appropriate because
the output is an artifact (the CScholar system) built to solve a defined
institutional problem. The descriptive component documents the existing
practice and the corpus; the evaluative component measures retrieval
effectiveness and system acceptability.

The build followed an **iterative and incremental prototyping** process, a
practical variant of Agile development:

1. Define requirements and scope.
2. Build a working vertical slice (authentication, catalog, search).
3. Test and demonstrate.
4. Collect feedback and add the next increment (semantic search, import,
   faculty views, analytics, audit).
5. Freeze, evaluate, and document.

Evidence of the iterations is visible in the project history: the initial
catalog and authentication phases, the real-data import, semantic indexing,
frontend redesign, bulk import, audit/logging, and analytics were delivered as
separate increments.

> If your adviser requires a named model, describe it as **iterative and
> incremental prototyping under the Agile umbrella** and cite Pressman &
> Maxim or Sommerville. Do not claim formal Scrum ceremonies unless you actually
> ran them.

### 3.2 Requirements

The system implements **21 functional requirements**:

| ID | Requirement | Phase |
|---|---|---|
| FR-01 | Students, faculty, and admins log in with institutional email and password. | 4 |
| FR-02 | Features are restricted by role (student, faculty, admin). | 4 |
| FR-03 | Admins can activate or deactivate accounts. | 4 |
| FR-04 | The system manages CEIT programs (BSIT, BSEE, BSCpE). | 5 |
| FR-05 | The system manages academic years and marks one active. | 5 |
| FR-06 | Faculty and admin create/edit thesis/capstone entries (students read-only). | 6 |
| FR-07 | Each entry is classified as Thesis or Capstone. | 6 |
| FR-08 | Each entry follows draft → approved → published → archived; archiving is reversible. | 6 |
| FR-09 | Each entry stores the location of its PDF. | 6 |
| FR-10 | The system records file metadata (name, path, size, MIME type). | 8 |
| FR-11 | Multiple authors link to one thesis in a meaningful order. | 7 |
| FR-12 | Multiple advisers link to one thesis. | 7 |
| FR-13 | Theses are classifiable under multiple categories. | 7 |
| FR-14 | Theses are taggable with multiple keywords. | 7 |
| FR-15 | The system generates and stores text embeddings for thesis chunks. | 12 |
| FR-16 | The system performs semantic (vector) search over thesis content. | 13 |
| FR-17 | The system recommends similar theses and logs match scores. | 14 |
| FR-18 | The system supports normal search with filters and logs search activity. | 11 |
| FR-19 | The system records the creating user and creation/update timestamps. | all |
| FR-20 | The data model covers CEIT only (no multi-college structure). | scope |
| FR-21 | The system keeps a student's saved studies and reading history on the account, so the library follows the student to another device. | 15 |

**Non-functional requirements implemented**

- Security: bcrypt hashes, 24-hour JWT, role and active-status recheck on every
  protected request, login throttling (5 failures / 15 minutes), security
  headers, protected PDF delivery, append-only audit log.
- Reliability: guarded lifecycle updates, foreign keys, restore drill, stale
  import-job recovery, best-effort logging that cannot fail the main action.
- Performance: HNSW vector index, batched embeddings, asynchronous indexing,
  connection pooling, skeleton loaders that preserve layout.
- Portability: one Flutter codebase for web and mobile; environment-based
  configuration; free-tier deployment.
- Maintainability: route/service/model separation, frozen API contract,
  normalized schema, automated tests.
- Usability: role-specific navigation, consistent design tokens, light/dark
  mode, responsive layouts, empty and error states.

### 3.3 System Architecture

```
┌──────────────────────────────────────────────────────────────┐
│  Flutter client (web + Android/iOS, one codebase)            │
│  Riverpod state · go_router · responsive role shells         │
└───────────────────────────┬──────────────────────────────────┘
                            │ HTTPS / JSON + JWT bearer
┌───────────────────────────▼──────────────────────────────────┐
│  FastAPI backend (Python 3.11, Uvicorn)                      │
│  Routes → services → models (raw psycopg3 SQL)               │
│  Auth · validation · role guards · audit · background jobs   │
└───────────────┬───────────────────────────────┬──────────────┘
                │                               │
┌───────────────▼───────────────┐   ┌───────────▼──────────────┐
│ PostgreSQL 18 + pgvector      │   │ Embedding runtime        │
│ schema: ceit_repo             │   │ all-MiniLM-L6-v2 (384-d) │
│ 21 tables · 27 FKs · HNSW     │   │ torch or ONNX/fastembed  │
└───────────────────────────────┘   └──────────────────────────┘
                │
┌───────────────▼──────────────────────────────────────────────┐
│ PDF storage: local uploads directory or S3-compatible       │
│ object storage (Neon Object Storage in production)           │
└──────────────────────────────────────────────────────────────┘
```

**Technology stack**

| Layer | Technology |
|---|---|
| Client | Flutter (Dart), Riverpod, go_router, `http`, `shared_preferences`, `file_picker`, `flutter_animate`, `google_fonts` |
| API | FastAPI 0.162, Uvicorn, Pydantic request models, PyJWT, bcrypt |
| Database | PostgreSQL 18, schema `ceit_repo`, pgvector 0.3.6, psycopg 3.2 with connection pool, raw SQL (no ORM) |
| AI/IR | Sentence Transformers `all-MiniLM-L6-v2` (384-d), FastEmbed/ONNX on memory-constrained hosts, PyMuPDF for text extraction, Tesseract for OCR |
| Storage | Local `backend/app/uploads` in development; Neon Object Storage (S3-compatible) in production |
| Deployment | Render Free (API), Neon (Postgres + object storage), GitHub Pages (web client) |
| Tooling | `pytest`-style script checks, Flutter test suite, API contract checker, demo preflight script, database dump/restore drill |

### 3.4 Data Model

**Schema:** `ceit_repo`
**Physical tables:** 21 = **18 domain + 3 operational**
**Foreign keys:** 27 = **23 domain + 4 operational** (FKs are relationships, not
tables: 21 tables can carry more than 21 FKs because a table may reference
several parents)
**Embedding dimension:** 384

**Domain tables (18)**

`users`, `programs`, `academic_years`, `theses`, `authors`,
`thesis_authors`, `advisers`, `thesis_advisers`, `categories`,
`thesis_categories`, `keywords`, `thesis_keywords`, `thesis_files`,
`thesis_embeddings`, `search_logs`, `recommendation_logs`, `saved_theses`,
`thesis_views`.

**Operational tables (3)**

| Table | Purpose |
|---|---|
| `thesis_reviews` | One row per lifecycle decision (reviewer, decision, note, timestamp) |
| `import_jobs` | Bulk-import preview, progress counters, per-row report, timestamps |
| `security_audit_log` | Append-only security trail (sign-ins, account, content, taxonomy, import, backfill); `entity_id` is polymorphic with no FK |

**Key relationships**

- `users 1:N theses` (creator)
- `programs 1:N theses`, `academic_years 1:N theses`
- `theses N:M authors` via `thesis_authors` (with `order_index`)
- `theses N:M advisers` via `thesis_advisers`
- `theses N:M categories` via `thesis_categories`
- `theses N:M keywords` via `thesis_keywords`
- `theses 1:N thesis_files`, `theses 1:N thesis_embeddings`
- `users 1:N search_logs`, `users 1:N recommendation_logs`
- `theses 1:N recommendation_logs` (source and recommended, two FKs)
- `theses 1:N thesis_reviews`
- `users 1:N import_jobs`
- `users 1:N security_audit_log` (`actor_id`, SET NULL)

**Normalization**

All 18 domain relations satisfy 1NF, 2NF, 3NF, and BCNF. The four junction
tables resolve the many-to-many relationships, and the two per-account relations
(`saved_theses`, `thesis_views`) use a composite key. The three operational
tables were verified separately and also satisfy 1NF-BCNF. Details:
`docs/normalization.md`.

**Integrity rules**

- `users.role CHECK IN ('student','faculty','admin')`
- `theses.research_type CHECK IN ('Thesis','Capstone')`
- `theses.status CHECK IN ('draft','approved','published','archived')`
- `import_jobs.status CHECK IN ('previewed','queued','running','completed','failed','cancelled')`
- `thesis_reviews.decision CHECK IN ('draft','approved','published','archived')`
- Unique: `users.username`, `users.email`, `programs.code`,
  `academic_years.name`, `categories.name`, `keywords.term`,
  `theses.accession_no`
- `programs` and `academic_years` use `ON DELETE RESTRICT`; deleting one in use
  returns a `409` with the study count.
- Category, author, adviser, and thesis deletes cascade only through their join
  rows; studies are never deleted as a side effect.

### 3.5 Core Algorithms

#### 3.5.1 Text extraction and chunking

1. Extract text from the PDF with PyMuPDF.
2. If extracted text is shorter than 200 characters, OCR the pages with
   Tesseract at 200 DPI (max 300 pages) and cache the text beside the PDF.
3. Build a **lead chunk** from `title + abstract`.
4. Append PDF body text.
5. Split into overlapping word windows: **200 words per chunk, 50-word
   overlap, maximum 200 chunks**.
6. Embed each chunk and store one `thesis_embeddings` row
   (`chunk_text`, `embedding vector(384)`, `model_name`).

#### 3.5.2 Semantic search

1. Embed the query with the same model.
2. For each published thesis, select its **nearest chunk**
   (`DISTINCT ON (t.id) ... ORDER BY t.id, embedding <=> query`).
3. Rank theses by best-chunk cosine similarity
   (`1 - (embedding <=> query)`).
4. Return the top *k* (API limit 1–20).
5. Log the query, result count, and `mode: semantic` to `search_logs`.

Only `status = 'published'` is searchable through this endpoint.

#### 3.5.3 Related research and recommendations

- Related research on a detail page uses the source thesis's **lead chunk**
  (lowest embedding id), excludes the source, and returns the nearest published
  studies.
- The student dashboard anchors on one row: the last study the student viewed or
  saved. The anchor is stored on the **account** (`thesis_views` /
  `saved_theses`), so it follows the student to another device; the client sends
  no history.
- A similarity floor of **0.35** is applied; remaining slots are filled with the
  newest published studies and labelled "New."
- Each displayed recommendation writes one `recommendation_logs` row.
- No learned user profile. The only per-student state is the bookmark row and
  the view row.

#### 3.5.4 Keyword search

Case-insensitive `ILIKE` over:

- `theses.title`
- `theses.abstract`
- `keywords.term`
- `authors.first_name`, `authors.last_name`
- `advisers.first_name`, `advisers.last_name`

Filters: program, academic year, research type, category, keyword. Sort: newest,
oldest, title A–Z, title Z–A. Keyword mode deliberately offers no "relevance" or
"most viewed" sort because it has no honest relevance score.

#### 3.5.5 Lifecycle transitions

| Target status | Allowed source statuses |
|---|---|
| `draft` | `approved`, `archived` |
| `approved` | `draft` |
| `published` | `approved`, `archived` |
| `archived` | `draft`, `published` |

- Faculty submissions always land as `draft`.
- Admin "Add Thesis" also creates a `draft`; publication is a separate decision.
- Only admins change status.
- The guarded `UPDATE` includes the source status in the `WHERE` clause, so two
  concurrent approvals cannot both succeed.
- Each decision writes a `thesis_reviews` row.
- Returning to `draft` clears `approved_by` and `approved_at` but preserves the
  note and review history.
- A study that was ever published or has an accession number is **retained**;
  hard delete is refused and only an explicit, audited purge can remove it.

#### 3.5.6 Duplicate guard

On create, normalize the title (trim, collapse whitespace, lowercase). If an
existing record has the same normalized title, return `409` with candidates.
Title-only match is reported as `exact_title`; title plus abstract as
`exact_title_and_abstract`. The submitter may confirm and proceed. The guard
never blocks submission permanently and never fails the request on a database
error.

### 3.6 Security Design

| Control | Implementation |
|---|---|
| Password storage | bcrypt hash (never plaintext) |
| Sessions | JWT HS256, 24-hour expiry, signed with `SECRET_KEY` |
| Session revocation | Token carries an HMAC fingerprint of the password hash; changing the password invalidates older tokens |
| Authorization | `login_required`, `admin_required`, role checks in routes; `is_active` rechecked on every protected request |
| Login throttling | 5 failed attempts per 15 minutes (in-memory; resets on restart) |
| Transport/headers | `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, restrictive `Permissions-Policy` |
| PDF access | Token required; unpublished PDFs restricted to staff and the submitter |
| Email privacy | Anonymous `/api/authors` and `/api/advisers` omit email; admins receive it |
| Audit | `security_audit_log` records sign-in success/failure/throttle, password change, user/taxonomy/thesis/import/backfill actions with actor, IP, user agent, timestamp; never passwords, tokens, or query strings |
| Request logging | Method, path, status, duration, user id, role; query strings excluded because PDF URLs carry `?token=` |
| Data privacy | No personal data in the audit details beyond actor identity; RA 10173 considered in the evaluation plan |

### 3.7 Dataset Construction

The pilot corpus was built from physical CEIT theses/capstones at the CSU
library:

1. Inventory the shelf and record accession numbers (accession numbers remain
   blank in the pilot by design).
2. Scan the front matter (title page, approval sheet, abstract, keywords) and,
   for a small showcase subset, the full manuscript.
3. OCR with Tesseract; cache the text beside each PDF.
4. Encode one metadata row per study in a CSV.
5. Import the batch: validate, copy PDFs, create/resolve programs, academic
   years, authors, advisers, categories, and keywords, then chunk and embed.
6. Import as `draft`, QA, then publish.

The importer is idempotent: re-running the same batch skips existing records
instead of duplicating them. The admin UI uses the same validation/import code
as the CLI, with a preview and per-row report.

**Current corpus profile (verified 2026-11-29 against the deployed database)**

| Attribute | Value |
|---|---|
| Published records | 19 |
| Research type | 19 Capstone, 0 Thesis |
| Programs | 18 BSIT, 1 BSEE, 0 BSCpE |
| Academic years | 18 × 2022–2023, 1 × 2023–2024 |
| Authors | 58 |
| Advisers | 10 (1 has an email) |
| Categories | 6 |
| Keywords | 82 |
| PDFs present | 19 |
| Embedding chunks | 462 (all `all-MiniLM-L6-v2`) |
| Average chunks per study | ≈ 24.3 |

### 3.8 Evaluation Design

#### 3.8.1 Retrieval effectiveness

- **Query set:** 10 labeled queries (5 keyword-style/verbatim, 4 paraphrase,
  1 person name).
- **Ground truth:** the expected thesis id(s), written from the corpus titles.
- **Metrics:** hit@1, hit@3, hit@5, mean reciprocal rank (MRR), mean latency.
- **Comparison:** keyword mode versus semantic mode on the same queries.
- **Honest limitation:** the queries were written from the titles, so this is a
  smoke test, not a blind benchmark. Report it as pilot evidence.

#### 3.8.2 System acceptability

- **Instrument:** 5-point Likert questionnaire based on ISO/IEC 25010.
- **Constructs:** functional suitability (5), usability (5), reliability (3),
  performance efficiency (3), security (3), portability (3), overall
  satisfaction (3); role sections for students (5), faculty (6), admin (7), and
  IT experts (18); 3 open-ended items.
- **Respondents:** students, faculty, admin staff, and 5–10 IT experts/panel
  members.
- **Sampling:** Slovin's formula for students if the population is known;
  total enumeration for faculty and admin; purposive sampling for IT experts.
- **Validity/reliability:** content validity by three experts (item-level CVI
  ≥ 0.67); pilot test with 10–15 respondents; Cronbach's alpha ≥ 0.70 per
  construct.
- **Analysis:** weighted mean per item and per construct; standard deviation;
  interpretation scale (4.21–5.00 highly acceptable; 3.41–4.20 acceptable;
  2.61–3.40 moderately acceptable; 1.81–2.60 not acceptable; 1.00–1.80 highly
  not acceptable); thematic analysis for open-ended responses.
- **Status:** the questionnaire and administration plan are complete
  (`docs/evaluation/survey_questionnaire_20261125.md`), but **no response data
  is recorded in the repository yet**. Chapter 4 must either report the survey
  once administered or clearly state that acceptability results are pending.

#### 3.8.3 Technical and functional verification

- Flutter static analysis and widget test suite.
- Backend `compileall` import check.
- Frozen API contract check (75 operations; server refuses to start on drift).
- Live API preflight script (11 checks, including PDF access with a student
  token).
- Database dump and restore drill with verified row counts.
- Manual walkthroughs of role flows.

### 3.9 Ethical Considerations

- The corpus is used with library and CEIT permission.
- No personal data is collected in the evaluation form beyond role, program, and
  year level; no names, student numbers, or emails.
- Participation is voluntary and anonymous; raw responses are stored privately
  and reported only as aggregates (RA 10173).
- `db/seed.sql` contains fictional demo data and is never loaded into a database
  that holds real records.
- Adviser emails are not invented; only a real, confirmed address is stored.

---

## 4. Chapter 4 — Results and Discussion

### 4.1 Implementation Status

The system is implemented end to end:

- Flutter web and mobile client with three role shells (student, faculty,
  admin), light/dark mode, responsive layouts.
- FastAPI backend with **75 documented operations** under a frozen contract.
- PostgreSQL database with **21 tables** (18 domain + 3 operational),
  **27 foreign keys**, and an HNSW vector index.
- 19 published records, 462 embedding chunks, 19 PDFs.
- Bulk import, lifecycle review, audit logging, analytics, and security
  controls.

### 4.2 Implemented Modules and Screens

**Public**

- Login, student self-registration.

**Student**

- Dashboard: greeting, metrics (published studies, programs, academic years,
  saved), recent studies, recommendations anchored on the last action.
- Repository: keyword/semantic toggle, 450 ms debounced search, quick topics,
  filters (type, program, year, category, keyword), sort, AI recommendation
  rail.
- Thesis detail: metadata, authors, adviser, abstract, PDF, save, share, cite
  (APA), related research, optional semantic match meter.
- Saved studies: All/Thesis/Capstone tabs, remove.
- Profile: identity, account information, saved preview, recent searches.

**Faculty**

- Dashboard: advisees, my theses, programs, reviews; clickable KPIs.
- My Theses: status filters, view, edit own drafts, delete with confirmation.
- Submit/Edit: draft creation, authors, categories, PDF attach, duplicate
  warning.
- My Students: searchable advisee roster with per-student study dialog.
- Programs: advised studies grouped by program.
- Analytics: status and research-type charts, program/year breakdowns.
- Settings: profile, session token copy, logout.

**Admin**

- Dashboard: real KPIs and repository analytics, recent activity, quick
  management.
- Thesis Management: searchable table, status filters, per-row and bulk
  approve/publish, view/edit/delete/purge.
- Add/Edit Thesis: metadata, authors, adviser, categories, keywords, PDF,
  duplicate handling.
- Bulk Import: CSV template, CSV + PDF upload, preview, import as drafts,
  progress polling, downloadable report.
- Programs & Tags: programs, academic years, categories, advisers; usage-aware
  delete with `409` and study counts.
- Users: create/edit, role filter, activate/deactivate (cannot deactivate self).
- Activity & Logs: activity feed, top searches with keyword/semantic split,
  security audit trail.
- Analytics: status donut, research-type donut, program bars, year columns, top
  searches.
- Settings: account, password change, AI/semantic index status, guarded rebuild.

> Current route inventory: 26 application routes plus a 404 route. `DESIGN.md`
> documents the main 20 screens; parameterized edit/detail variants and the
> bulk-import route account for the difference.

### 4.3 Database Implementation Results

- 21 physical tables; 18 domain, 3 operational.
- 27 foreign keys (23 domain, 4 operational).
- 4 junction tables for the many-to-many relationships.
- 7 unique constraints.
- HNSW index on `thesis_embeddings.embedding` using `vector_cosine_ops`.
- Indexes on thesis program, year, status, creator, and embeddings by thesis.
- `ceit_repo` schema isolates all objects.
- Normalization verified at 3NF and BCNF for all domain relations.

**Live database counts (2026-12-02)**

| Item | Count |
|---|---|
| Theses | 19 (all published) |
| Authors | 58 |
| Advisers | 9 |
| Users | 34 (1 admin, 7 faculty, 26 students; all active) |
| Programs | 3 |
| Academic years | 5 |
| Categories | 6 |
| Keywords | 82 |
| Embedding chunks | 462 |
| Thesis reviews | 66 |
| Import jobs | 1 |
| Search logs | 923 |
| Recommendation logs | 2616 |

### 4.4 Retrieval Evaluation Results

**Setup:** 19 published records, `all-MiniLM-L6-v2`, top-3 cutoff, 10 labeled
queries. Keyword mode matches one contiguous substring; semantic mode embeds the
query and ranks chunks by cosine similarity.

| Metric | Keyword | Semantic |
|---|---|---|
| Hit@1 | 6/10 | 8/10 |
| Hit@3 | 6/10 | 9/10 |
| MRR | 0.60 | 0.85 |
| Mean latency | ~10 ms | ~32 ms |

- Semantic-only wins: **3**
- Keyword-only wins: **0**
- Person-name query: keyword returned the adviser's four theses; semantic
  returned only the content-nearest one. This is expected: a name is an
  identifier, not a topic.
- Known miss: "finding a place to stay near campus" should retrieve the
  boarding-house mapping study but ranked a hometel study first. This is the
  documented 9/10, not 10/10.

**Per-query highlights**

| Query | Type | Keyword | Semantic |
|---|---|---|---|
| `library` | verbatim | Hit | Hit (48%) |
| `detecting cars on the road` | paraphrase | Miss | Hit (57%) |
| `monitoring electricity of a transformer` | paraphrase | Miss | Hit (56%) |
| `vacation leave` | paraphrase | Miss | Hit (24%) |
| `driver's license` | verbatim | Hit | Hit (35%) |
| `Vistal` | person | Hit (3 of 4) | Miss (content-nearest only) |

**Interpretation.** Semantic retrieval recovers paraphrases that literal search
cannot, at a modest latency cost (tens of milliseconds at this corpus size). It
does not replace keyword search: exact names and phrases remain a keyword
strength. The correct product decision is to expose both modes, which the system
does.

### 4.5 Functional and Technical Test Results

| Check | Result |
|---|---|
| Flutter static analysis | Clean |
| Flutter test suite | **619 passing** across 58 test files (latest recorded run, 2026-12-02) |
| Backend compile/import check | Clean |
| API contract | **PASS — 75 operations**, no drift |
| Live demo preflight | **11/11 PASS** on the live corpus (including "19 published theses" and three published PDFs opened with a student token) |
| Database restore drill | Counts matched the Nov 21 backup: 19 theses (all published there), 58 authors, 10 advisers, 38 reviews, 462 chunks, 1 import job |
| Login throttling | 6th failed attempt returns `429` |
| Delete safety | In-use program/year returns `409` with study count; no study deleted |
| Security headers | Present on responses |
| Audit writes | Sign-in, deactivation, category delete each leave a row |

> Test-count note: the repository contains 318 top-level test declarations
> across 58 files; the recorded passing count is 619 because several tests are
> parameterized/table-driven. Use the recorded run result, not the declaration
> count, in the manuscript.

### 4.6 Security and Privacy Results

- Passwords are bcrypt hashes; no plaintext password is stored.
- Tokens are signed JWTs with a 24-hour expiry and a password fingerprint that
  revokes older sessions after a password change.
- Deactivated accounts fail every protected request immediately.
- Students cannot see drafts; the list, detail, and PDF endpoints return 404 for
  unauthorized unpublished records.
- Anonymous author/adviser payloads omit email.
- PDFs require a token.
- Sign-ins, failures, throttles, account changes, taxonomy edits, imports, and
  backfills are audited with actor, IP, and timestamp; secrets and query strings
  are never stored.
- Request logs exclude query strings.

### 4.7 Qualitative Feedback from IT Staff

On 2026-11-26, two IT staff reviewers (Sir Leo and Sir Ang) walked through the
system. Their feedback and the implemented responses:

| Feedback | Response |
|---|---|
| "What is the AI in the title? Where is it implemented?" | Added an AI explainer on the recommendation rail and student card; added an admin Semantic Index card; documented the model and cosine ranking; added a keyword-vs-semantic demo scene. |
| Wanted logs, monitoring, and security features | Real search KPIs, unified activity feed, security audit log, login throttling, security headers, honest Security settings. |
| "What is the purpose of deactivate?" | Added helper copy: reversible suspension, preserves studies/history, blocks access immediately, cannot deactivate self. |
| Program rows should show their studies | Tapping a program opens its study list; same for academic years/categories where useful. |
| What happens when a year/category is deleted? | Usage pre-check returns `409` with a study count; categories warn that the tag is removed but studies remain; years can be set inactive; no cascade delete of studies. |
| Settings page should be honest | Account, Security, System/AI status, About; no fake global toggles. |
| Faculty Programs card had no page | Added `/faculty/programs`; wired all KPI cards. |
| Analytics should have graphs | Added admin and faculty analytics with status/type donuts, program bars, year columns, top searches. |

This feedback led to a schema addition approved by the owner: the
`security_audit_log` table (2026-11-27). No existing table or column was changed.

### 4.8 Discussion

**On retrieval.** The measured gap between keyword and semantic mode is
consistent with the literature on vocabulary mismatch. Keyword hit@3 was 6/10;
semantic was 9/10. The three semantic-only wins were paraphrases. The one
keyword-only strength was a person name, which is expected because names are
identifiers rather than topics. The result supports a hybrid interface rather
than replacing keyword search.

**On corpus size.** Nineteen records is a pilot, not a production collection.
Hit@3 on 19 records is easier than hit@3 on 300, and the queries were written
from the titles. The result should be reported as a smoke test that demonstrates
the mechanism and the direction of the effect, not as a claim of production
accuracy. The known paraphrase miss is evidence that the embedding space is
sparse at this size.

**On recommendations.** The recommendation feed is content-based and anchored on
the last viewed or saved study. It is explainable ("Because you viewed X") and
requires no per-user table. It is not a learned profile. At this corpus size,
the same algorithm powers both "Related research" and the dashboard feed; that
is a feature (one concept, two entry points), not a shortcut.

**On governance.** The lifecycle and audit trail change the system from a search
demo into an institutional tool. Drafts never reach the public repository;
faculty submissions are reviewed; every decision is attributable. The delete
semantics protect the corpus: a program or year in use cannot be removed, and a
category delete removes only the tag.

**On usability and trust.** The IT staff feedback focused on visibility and
honesty: show the AI, show the logs, explain deactivation, explain deletion.
Those are trust requirements, not cosmetic ones. The implemented responses make
the system's behavior inspectable.

**On limitations.** The current corpus is all capstones from two academic years,
mostly BSIT, so the Thesis/Capstone and multi-program features are implemented
but not yet demonstrated at scale. The acceptability survey is prepared but not
yet administered. People pages, faculty/admin semantic search UI, and embedding-based
near-duplicate detection remain capstone work.

---

## 5. Chapter 5 — Conclusion and Recommendations

### 5.1 Conclusion

The study designed, developed, and evaluated CScholar, a web- and mobile-based
thesis and capstone repository for CEIT. The system addresses the fragmentation
and vocabulary-mismatch problems of the current practice by combining a
normalized relational catalog, a controlled publishing workflow, and two
retrieval modes.

Specifically:

1. **Data model.** A normalized PostgreSQL schema with 18 domain tables and 3
   operational tables, 27 foreign keys, and four junction tables stores the
   corpus without redundancy and with referential integrity. Two of the domain
   tables hold the student's own bookmarks and reading history.
2. **Role-based workflow.** Students, faculty, and administrators receive
   distinct capabilities enforced by the API. Faculty submissions and admin
   additions start as drafts; only administrators approve, publish, or archive.
   Every decision is recorded.
3. **Search.** Keyword search is fast and precise for exact terms; semantic
   search retrieves paraphrases that keyword search misses. On ten labeled
   queries, semantic hit@3 was 9/10 versus 6/10, and MRR was 0.85 versus 0.60.
4. **Recommendations.** Content-based related research and a dashboard feed
   anchored on the last viewed or saved study provide explainable discovery
   without a learned user profile.
5. **Administration.** Bulk import, taxonomy management, user management,
   analytics, and an append-only audit trail make the repository operable and
   accountable.
6. **Quality.** Automated tests, a frozen API contract, a preflight script, and
   a restore drill provide evidence of functional and operational reliability.

The system therefore meets its general objective at pilot scale. Its main
limitation is corpus size, not missing functionality: 19 records are enough to
demonstrate the mechanism but not enough to claim production-grade retrieval
accuracy.

### 5.2 Recommendations

**For the institution**

1. Grow the corpus to 100–150 records, then 300, before treating retrieval
   metrics as stable.
2. Assign library accession numbers and complete adviser email records so
   faculty links work for all advisees.
3. Adopt the lifecycle and audit trail as official practice: drafts are reviewed
   before publication, and decisions are recorded.
4. Train students and faculty on the difference between keyword and semantic
   modes, and on when to use each.

**For the system / capstone phase**

1. Run a blind retrieval evaluation on a larger corpus with queries written by
   users who did not see the titles.
2. Add people/adviser pages and semantic search parity in the faculty and admin
   shells.
3. Add embedding-based near-duplicate detection on the review screen (warn, do
   not block).
4. Add scheduled cleanup of abandoned bulk-import staging folders.
5. Consider a reranker or hybrid scoring (keyword + vector) if the corpus grows
   enough to justify the complexity.
7. Harden deployment: persistent job queue, external rate-limit store, backup
   automation, and monitoring.

**For future researchers**

1. Replicate the evaluation on a multi-college or multi-institution corpus.
2. Compare `all-MiniLM-L6-v2` with larger or domain-tuned embedding models.
3. Study user trust in semantic retrieval, especially how users interpret
   similarity percentages.
4. Investigate privacy-preserving personalization that keeps personal state to
   the minimum (today: one bookmark row and one view row per study).

---

## 6. IMRAD Crosswalk

| IMRAD section | Corresponding chapter | Source in this file |
|---|---|---|
| **Introduction** | Chapter 1 | §1.1–1.7 |
| **Methods** | Chapter 3 | §3.1–3.9 |
| **Results** | Chapter 4 | §4.1–4.7 |
| **Discussion** | Chapter 4 (discussion) and Chapter 5 | §4.8, §5.1–5.2 |
| **Literature** (extended IMRAD) | Chapter 2 | §2.1–2.9 |

**Suggested IMRAD abstract structure**

1. Context: CEIT produces theses/capstones but they are fragmented and hard to
   search by meaning.
2. Objective: design, develop, and evaluate a role-aware semantic repository.
3. Methods: design and development research; Flutter + FastAPI + PostgreSQL +
   pgvector + `all-MiniLM-L6-v2`; 19-record pilot; 10-query retrieval test;
   ISO 25010 acceptability instrument.
4. Results: 19 records, 462 chunks; semantic hit@3 9/10 vs keyword 6/10; MRR
   0.85 vs 0.60; 619 tests passing; 75-operation locked API.
5. Conclusion: the system meets its objective at pilot scale; corpus growth and
   blind evaluation are the next steps.

---

## 7. Fact Sheet — Numbers to Keep Consistent

| Fact | Value |
|---|---|
| Physical tables | **21 = 18 domain + 3 operational** |
| Operational tables | `thesis_reviews`, `import_jobs`, `security_audit_log` |
| Foreign keys | **27** (23 domain + 4 operational) |
| Domain columns (actual `schema.sql` count) | **96** |
| Operational columns | **34** (6 + 16 + 12) |
| API operations | **75** (frozen contract) |
| Records | **19, all published** |
| Authors / advisers / users | **58 / 9 / 34** (34 accounts include Lab 5 test accounts and later sign-ups) |
| Embedding chunks | **462** |
| Embedding model | `all-MiniLM-L6-v2`, **384 dimensions** |
| Chunk settings | 200 words, 50 overlap, max 200 chunks |
| Keyword retrieval | hit@1 6/10, hit@3 6/10, MRR 0.60, ~10 ms |
| Semantic retrieval | hit@1 8/10, hit@3 9/10, MRR 0.85, ~32 ms |
| Semantic-only wins | 3/10; keyword-only wins 0/10 |
| Frontend tests | 619 passing (58 files) |
| Preflight | 11/11 pass on the live corpus |
| Restore drill | Counts matched the Nov 21 backup |
| Lifecycle | `draft → approved → published → archived` |
| Status transition guard | Source status in `WHERE`; `409` on conflict |
| Similarity floor | 0.35 |
| Login throttle | 5 failures / 15 minutes |
| Deployed web app | `https://tr1tech.github.io/CScholar/` |
| Deployed API | `https://cscholar-api.onrender.com` (`/api/health` ok) |

### 7.1 Live deployment snapshot (2026-12-02)

Verified read-only against the deployed Neon branch and both public services
after the account-state release:

| Item | Value |
|---|---|
| Web app | GitHub Pages, workflow "Deploy web app" succeeded 14:05 UTC |
| API | Render, `/api/health` returns `status: ok`; `/api/me/*` live |
| Database | Neon `production` branch; `saved_theses` + `thesis_views` present |
| Tables / FKs / operations | 21 (18 + 3) / 27 / 75 |
| Records | **19, all published**; 19 PDFs |
| Accounts | 34: 1 admin, 7 faculty, 26 students (31 at the 29 November snapshot) |
| Corpus metadata | 58 authors, 9 advisers, 462 chunks, 3 programs |
| Account-state rows | 6 bookmarks, 21 views (from student sign-ups after the freeze) |
| Tests | 619 passing; analyze clean; contract 75/75 |
| Preflight | **11/11 PASS**, including "19 published theses" (2026-11-29) |
| Branding | CScholar mortarboard icon (green `#174F3D`) on the web favicon, PWA icons, Android launcher (adaptive + legacy) and iOS AppIcon; browser tab reads **CScholar** |

> **Corpus note:** records 57–59 were republished through the admin
> `POST /api/theses/bulk-status` workflow on 2026-11-29, so the live database
> and `demo_preflight.py` now agree at **19 published**. The Nov 21 backup is
> still the restore point; after restoring it, re-run `db/account_state.sql`
> (and `db/security_audit_log.sql` if needed) before the preflight.
>
> **Branding and copy note:** the web shell previously shipped the Flutter
> template title (`frontend`) and logo. Both now use the app's own identity:
> `CSUMark`'s green tile with the white mortarboard. Screen copy also avoids em
> dashes; a colon, period or comma carries the same pause, which keeps the
> rendered text stable in narrow cards and at 200% text.

---

## 8. Limitations and Claims to Avoid

### 8.1 Honest limitations

- **Small corpus.** 19 records; metrics are pilot evidence, not production
  accuracy.
- **Convenience sample of queries.** The 10 queries were written from the titles;
  this is not a blind benchmark.
- **All capstones.** The current corpus has 0 theses and 0 BSCpE records, so the
  classification and multi-program features are implemented but not fully
  exercised.
- **Two academic years.** Most records are 2022–2023.
- **Recommendations are not a learned profile.** They are content similarity
  anchored on the last action, stored on the account.
- **Saved studies and reading history are per account**, not per device.
- **No people pages** or scholar metrics.
- **Duplicate detection is exact-title only**; embedding-based near-duplicate
  detection is future work.
- **Acceptability survey results are pending** at the time of this snapshot.
- **Audit table missing in the local database** (see §9); the schema and the
  production Neon branch include it.

### 8.2 Claims to avoid

| Do not say | Say instead |
|---|---|
| "99% accurate" | "hit@3 9/10 on ten labeled queries, 19 records" |
| "The AI understands and recommends" | "Semantic similarity ranks the nearest published studies" |
| "Personalized to your interests" | "Anchored on your last viewed or saved study" |
| "We have 16 tables" | "18 domain + 3 operational = 21" |
| "Students can upload" | "Faculty and admins create; students are read-only" |
| "Add Thesis publishes immediately" | "It saves a draft; an admin approves and publishes" |
| "Production-ready" | "Pilot build with a 19-record corpus" |
| "ChatGPT for theses" | "Sentence embeddings plus pgvector, not a generative model" |
| "It learns over time" | "It ranks content similarity; there is no learned user profile" |
| "All CEIT studies" | "19 complete records with PDFs and metadata, growing" |

---

## 9. Documentation Drift and Environment Notes

These are real inconsistencies between the docs and the current code/database.
Resolve them before submitting the manuscript so your numbers and descriptions
match.

| # | Issue | Current truth (2026-11-29) | What to write |
|---|---|---|---|
| 1 | `AGENTS.md` says raw psycopg (v3); `README.md` says psycopg2 | Code uses **psycopg 3.2** with `psycopg_pool` | Say "psycopg 3" |
| 2 | Older docs say 62, 63 or 64 API operations | `backend/api_contract.json` has **75** (the 11 `/api/me/*` operations were added on 2026-11-29) | Say 75 and cite the contract |
| 3 | Data dictionary numbered totals vs a raw schema count | **92 labeled domain attributes (+ `accession_no` = 93)**; a direct `schema.sql` count is **96** because `theses` has three approval columns (`approved_by`, `approved_at`, `review_notes`) outside the 11-row section | Use 93, or say "93 numbered attributes plus 3 approval columns" |
| 4 | ERD FK count and relationship list | **Resolved 2026-12-02**: `db/schema.sql` and the live Neon database both have **27** FKs (23 domain + 4 operational). ERD v1.5 lists all 27. The only FK missing from the earlier count was `theses.approved_by`, present in the schema since 2026-11-13; `security_audit_log.actor_id` was already counted, so the total moved 26 → 27 | Say 27 FKs; tables stay 21 (18 domain + 3 operational), because FKs are relationships, not tables |
| 5 | `DESIGN.md` says admin Add Thesis is forced to `published` | Current UI sends `status: 'draft'` on create | Say "admin additions start as drafts" |
| 6 | Old test count 536 | Latest recorded run: **619 passing across 58 test files** | Use 619 as "tests passed" |
| 7 | Older docs said 19 published while three were mid-review | Live database (2026-11-29): **19 published** after republishing 57–59 through the admin workflow | Say "19 published records" |
| 8 | Docs say 23 or 26 users | Live database: **34 accounts** (1 admin, 7 faculty, 26 students); it was 31 at the 29 November snapshot | Use 34, or 23 when describing the Nov 21 backup; note the test accounts |
| 9 | `DESIGN.md` says recommendations use "most recent record" | Current code uses the **last viewed or saved** account row | Use "last viewed or saved" |
| 10 | README/docs said 62 operations | Contract is 75 | Update before submission |
| 11 | `theses` approval columns are outside the data-dictionary numbering | `approved_by`, `approved_at`, `review_notes` | Mention them in Chapter 3 |
| 12 | Restore drill uses the Nov 21 backup (19 published) | After restoring, the account tables are missing unless re-applied | Run `db/account_state.sql` after a restore, then `demo_preflight.py` |
| 13 | `demo_preflight.py` requires 19 published | Republished 57–59 through `POST /api/theses/bulk-status` on 2026-11-29; preflight **11/11** | Keep the preflight as-is |
| 14 | `api_testing_guide.md` had stale ids and counts | Thesis **41–59 all published**; 34 accounts | Use `GET /api/theses` and `GET /api/users` on the day |
| 15 | Recommendation copy "device-local" in old notes | State is on the account since 2026-11-29 | Say "per account, follows the student" |
| 16 | The web shell and app icons still carried the Flutter template identity | `index.html`/`manifest.json` name CScholar; favicon, PWA, Android and iOS icons all use the `CSUMark` green mortarboard | Describe the app as CScholar with the green mortarboard icon; do not screenshot the old template logo |

**Placeholders you must fill**

- Researchers' names, adviser, panel members, school year, submission date.
- Actual survey respondents and computed means/SD/Cronbach's alpha.
- Official SDG mapping (the repository says it is required but no approved
  mapping exists; SDG 4 and SDG 9 are the defensible candidates).
- Library accession numbers (blank by design in the pilot).
- Real faculty email addresses (only one is seeded, for the demo account).

---

## Appendix A — API Surface (75 Operations)

**System:** `GET /health`, `GET /api/health`, `GET /api/db-test`,
`GET /api/stats/summary`

**Auth:** `POST /api/auth/register`, `POST /api/auth/login`,
`PUT /api/auth/password`, `GET /api/auth/me`

**Users (admin):** `GET /api/users`, `POST /api/users`,
`PUT /api/users/{user_id}`, `PUT /api/users/{user_id}/active`

**Theses:** `GET /api/theses`, `GET /api/theses/{id}`,
`GET /api/theses/{thesis_id}/pdf`, `POST /api/theses`,
`PUT /api/theses/{id}`, `DELETE /api/theses/{id}`,
`POST /api/theses/bulk-status`, `POST /api/theses/{id}/purge`

**Search:** `POST /api/embeddings/search`, `GET /api/theses/{id}/recommend`,
`POST /api/recommendations`

**Embeddings (admin):** `POST /api/embeddings/generate/{thesis_id}`,
`POST /api/embeddings/generate-bulk`, `GET /api/embeddings/bulk-status`

**Dashboard:** `GET /api/dashboard/stats`, `GET /api/dashboard/recent-activity`,
`GET /api/faculty/dashboard`, `GET /api/faculty/activity`,
`GET /api/faculty/theses`, `GET /api/faculty/advisees`,
`GET /api/faculty/analytics`

**Account (the signed-in user's own rows, 2026-11-29):**
`GET /api/me/saved-theses`, `POST /api/me/saved-theses/{thesis_id}`,
`DELETE /api/me/saved-theses/{thesis_id}`, `DELETE /api/me/saved-theses`,
`GET /api/me/history`, `POST /api/me/history/{thesis_id}`,
`DELETE /api/me/history/{thesis_id}`, `DELETE /api/me/history`,
`GET /api/me/recent-searches`, `DELETE /api/me/recent-searches`,
`POST /api/me/state/import`

**Metadata:** `GET /api/programs`, `GET /api/academic-years`,
`GET /api/categories`, `GET /api/keywords`, `GET /api/authors`,
`GET /api/advisers`, `GET /api/research-types`

**Metadata CRUD (admin unless noted):**
`POST /api/authors` (admin or faculty), `PUT /api/authors/{id}`,
`DELETE /api/authors/{id}`, `POST /api/advisers`,
`PUT /api/advisers/{id}`, `DELETE /api/advisers/{id}`,
`POST /api/categories`, `PUT /api/categories/{id}`,
`DELETE /api/categories/{id}`, `POST /api/programs`,
`PUT /api/programs/{id}`, `DELETE /api/programs/{id}`,
`POST /api/academic-years`, `PUT /api/academic-years/{id}`,
`DELETE /api/academic-years/{id}`

**Upload/OCR:** `POST /api/upload/pdf`, `POST /api/ocr/pdf`

**Bulk Import (admin):** `GET /api/import/template`,
`POST /api/import/preview`, `POST /api/import/{job_id}/run`,
`GET /api/import/{job_id}`, `GET /api/import/{job_id}/report`,
`DELETE /api/import/{job_id}`

**Audit (admin):** `GET /api/admin/audit-logs`

**Docs:** `GET /docs`, `GET /swagger.json` (excluded from the locked operation
count)

> The server refuses to start if the route set, tags, or allowed roles drift from
> `backend/api_contract.json`. Check offline with
> `python scripts/check_api_contract.py`.

---

## Appendix B — Table Inventory

| # | Table | Type | Columns |
|---|---|---|---|
| 1 | `users` | domain | 8 |
| 2 | `programs` | domain | 5 |
| 3 | `academic_years` | domain | 6 |
| 4 | `theses` | domain | 15 |
| 5 | `authors` | domain | 6 |
| 6 | `thesis_authors` | domain (junction) | 3 |
| 7 | `advisers` | domain | 6 |
| 8 | `thesis_advisers` | domain (junction) | 2 |
| 9 | `categories` | domain | 4 |
| 10 | `thesis_categories` | domain (junction) | 2 |
| 11 | `keywords` | domain | 3 |
| 12 | `thesis_keywords` | domain (junction) | 2 |
| 13 | `thesis_files` | domain | 8 |
| 14 | `thesis_embeddings` | domain | 6 |
| 15 | `search_logs` | domain | 6 |
| 16 | `recommendation_logs` | domain | 6 |
| 17 | `thesis_reviews` | operational | 6 |
| 18 | `import_jobs` | operational | 16 |
| 19 | `security_audit_log` | operational | 12 |

**Domain column total:** 88
**Operational column total:** 34
**Grand total:** 122

---

## Appendix C — Glossary of Implementation Terms

| Term | Meaning in the codebase |
|---|---|
| `ceit_repo` | PostgreSQL schema holding every CScholar object |
| `thesis_embeddings.embedding` | `vector(384)` column storing sentence embeddings |
| `HNSW` | Approximate nearest-neighbor index used for vector search |
| `<=>` | pgvector cosine distance operator |
| `hnsw.ef_search` | Per-session search breadth; set to 100 |
| `lead chunk` | The first chunk (title + abstract), lowest embedding id; used as the recommendation source |
| `pipeline` | CSV/PDF → validation → DB rows → PDF copy → chunk → embed → report |
| `draft` | Internal state; not visible in the public repository |
| `approved` | Reviewed but not yet public |
| `published` | Publicly searchable and openable |
| `archived` | Removed from public view but retained; can be restored |
| `retained` | A record that was ever published or has an accession number; hard delete refused |
| `purge` | Explicit, audited hard delete of a retained record (admin only) |
| `Semantic match` | UI badge for a cosine similarity score |
| `AI Recommendations` | Product label for the repository recommendation rail; scores are semantic similarity |
| `Related research` | Detail-page nearest-neighbor list |
| `seeded by your last action` | Recommendation anchor explanation; not a learned profile |

---

## Appendix D — Implementation freeze (2026-11-29)

The implementation is **frozen for the 2026-12-04 defense**. From the freeze
commit onward, no source, schema, or API change is made unless the owner
explicitly unfreezes it. The scope, verification, and unfreeze procedure are
recorded in [`freeze_20261129.md`](freeze_20261129.md).

**Allowed after the freeze**

- Documentation, defense scripts, and copy fixes that change no behaviour.
- Operational steps: database restore, `demo_preflight.py`, redeploying the
  same commit, applying the already-approved `db/account_state.sql` to another
  environment.
- Fixing a blocking defect with explicit owner approval, recorded as an
  unfreeze entry in the freeze file.

**Not allowed**

- New endpoints, tables, columns, features, or refactors.
- Changing `demo_preflight.py` to accept a drifted dataset.
- "Quick fixes" during the defense window.

**Planned, not started:** the post-defense backlog in
[`post_defense_plan_copy_and_access.md`](post_defense_plan_copy_and_access.md)
(copy requests, PDF access control). It requires owner decisions and, for its
phase B, a new schema approval.
