# CScholar — Role Study Guide (Defense Prep)

| Field | Value |
|---|---|
| Purpose | Study guide: how every function works for **student**, **faculty**, and **admin** |
| Build | Frozen 2026-11-29, defense 2026-12-04 |
| Verified against | `backend/app/routes/*`, `backend/app/auth.py`, `backend/app/models.py`, `frontend/lib/core/router/app_router.dart` |
| Corpus | 19 published CEIT capstones, 462 embedding chunks |

> Use this to answer "walk me through what a student/faculty/admin can do."
> Keep the numbers in §9 exact. §10 lists the traps that cost points.

---

## 1. The 30-second version

CScholar is one repository for CEIT thesis and capstone records. Every record is
a **bibliographic row first** (title, abstract, type, program, year, status,
authors, adviser, categories, keywords, PDF) and a **file second**. Three roles
share the same catalog but see different capabilities:

- **Student** — read-only public corpus, plus their own saved list and history.
- **Faculty** — sees the studies they advise, submits drafts, edits/deletes only
  their own drafts. Cannot publish.
- **Admin** — owns the lifecycle: review, approve, publish, archive, purge, plus
  users, taxonomy, bulk import, analytics, audit.

Two retrieval modes sit on top of the same data: literal **keyword** search and
meaning-based **semantic** search (sentence embeddings + pgvector).

---

## 2. Architecture in one picture

```
Flutter (web + Android/iOS, one codebase)
   │  Riverpod state, go_router role shells
   │  HTTPS / JSON + JWT bearer
FastAPI (Python 3.11)
   │  Routes → services → models (raw psycopg3 SQL, no ORM)
   │  role guards, validation, audit, background jobs
PostgreSQL 18 + pgvector          Embedding runtime
   schema ceit_repo                all-MiniLM-L6-v2 (384-d)
   21 tables, 27 FKs, HNSW         torch or ONNX/fastembed
   │
PDF storage: local uploads dir, or S3-compatible object storage in production
```

**Why this matters in defense:** authorization is enforced **in the API**, not by
hiding buttons. The Flutter router is a convenience layer; the server is the
safety net. Say that before a panelist asks.

---

## 3. The core object: one thesis record

| Attribute | Where it lives |
|---|---|
| Title, abstract, research type (`Thesis`/`Capstone`), status | `theses` |
| Program, academic year | `programs`, `academic_years` (FK) |
| Authors (ordered) | `authors` via `thesis_authors.order_index` |
| Adviser | `advisers` via `thesis_advisers` |
| Categories (many) | `categories` via `thesis_categories` |
| Keywords (many) | `keywords` via `thesis_keywords` |
| PDF file metadata | `thesis_files` (name, path, size, MIME) |
| Semantic chunks | `thesis_embeddings` (`vector(384)`) |
| Lifecycle decisions | `thesis_reviews` (one row per decision) |
| Search / impression logs | `search_logs`, `recommendation_logs` |

Rules that apply to all three roles:

- A study has **at least one author**, **at least one category**, and **exactly
  one adviser** (primary).
- The adviser is **required**. Admin chooses it; on a faculty submission it is
  the signed-in faculty member and the field is read-only.
- Faculty submissions and admin additions both start as **draft**.

---

## 4. Lifecycle (memorize this table)

```
draft ──approve──▶ approved ──publish──▶ published ──archive──▶ archived
  ▲                    │                     │                      │
  └────return──────────┘                     └──────archive─────────┘
  ◀──────────────── restore to draft ───────────────────────────────┘
```

| Target status | Allowed source statuses |
|---|---|
| `draft` | `approved`, `archived` |
| `approved` | `draft` |
| `published` | `approved`, `archived` |
| `archived` | `draft`, `published` |

Key facts:

- **Only admins change status.** Faculty cannot approve, publish, archive, or
  restore.
- The `UPDATE` puts the **source status in the `WHERE` clause**. Two concurrent
  approvals cannot both succeed; the loser gets `409`.
- Every decision writes a `thesis_reviews` row (reviewer, decision, note, time).
- Returning to `draft` clears `approved_by` / `approved_at` but **keeps the
  note and the review history**.
- **Retained record:** a study that was ever published or has an accession
  number cannot be hard-deleted. Archive it instead. Only an explicit, audited
  **purge** (admin, with a recorded reason) destroys it.
- Students never see `draft` or `approved`. Detail and PDF endpoints return
  **404**, not 403, so the record's existence is not leaked.

---

## 5. Student — every function

Students are **read-only for the corpus**. Their only writes are to their own
account state.

### 5.1 Account

| Function | How it works |
|---|---|
| Register | Self-service. `POST /api/auth/register` always creates role `student` — a registrant cannot choose faculty/admin. Password minimum 6 characters. Duplicate username/email → `409`. |
| Sign in | Email + password → JWT (24 h). Deactivated and wrong-password both return the same `401 Invalid credentials`, so the API does not confirm an account exists. |
| Sign out | Client drops the token. |
| Change password | Any role. Rotates the password fingerprint, which **invalidates older tokens**. |
| Profile | Identity, account info, saved preview, recent searches. |
| Mobile | Native builds are **student-only**. A faculty/admin account that signs into the phone app is bounced to login with "please use the web version." |

### 5.2 Dashboard

- Greeting + metrics: published studies, programs, academic years, saved count.
- Recent published studies.
- **Recommendation feed** anchored on the student's last viewed or saved study.
  With no history it falls back to newest published studies, labelled
  "New in the repository."
- Caption says why a row is there ("Because you viewed X"), not a fake profile.

### 5.3 Repository / Research (search)

| Function | Detail |
|---|---|
| Mode toggle | **Keyword** or **Semantic**. |
| Debounce | 450 ms, so typing does not fire a request per keystroke. |
| Filters | Research type, program, academic year, category, keyword. |
| Sort | Newest, oldest, title A–Z, title Z–A. No "relevance" sort in keyword mode because there is no honest relevance score. |
| Quick topics | Shortcut chips into common queries. |
| Recommendation rail | Content-similar studies shown beside results. |
| Visibility | Only `status = 'published'`. `approved` is internal and never appears in public browse. |

### 5.4 Thesis detail

- Full metadata, ordered authors, adviser, program, year, type.
- Abstract.
- **Read PDF** — served from a token-protected endpoint, opens in a new tab with
  `?token=`. Unpublished PDFs are limited to authorized users.
- **Save** (bookmark), **Share**, **Cite (APA)**.
- **Related research** — nearest published studies by embedding similarity.
  This is *not* personalized and does not use view history. Do not call it an AI
  recommendation.
- Optional **semantic match meter** when arriving from a semantic result.

### 5.5 Saved and history (per account, not per device)

| Function | Endpoint |
|---|---|
| List saved | `GET /api/me/saved-theses` |
| Save / unsave | `POST` / `DELETE /api/me/saved-theses/{id}` |
| Clear all saved | `DELETE /api/me/saved-theses` |
| Reading history | `GET /api/me/history`, `POST /api/me/history/{id}`, delete one/all |
| Recent searches | `GET` / `DELETE /api/me/recent-searches` |
| One-time import | `POST /api/me/state/import` (migrates old device-local state) |

Why: a student's saved list and history must follow the account to another
machine. This is the owner-approved 2026-11-29 change (`saved_theses`,
`thesis_views`).

Saved screen has **All / Thesis / Capstone** tabs and a remove action.

### 5.6 What a student cannot do

- Create, edit, delete, approve, publish, archive, or purge a study.
- See drafts or approved-but-unpublished records.
- Open an unpublished PDF.
- Access `/admin/*` or `/faculty/*` (router redirects; API also returns 403).
- See adviser/author emails in anonymous payloads.

---

## 6. Faculty — every function

Faculty are **contributors and advisers**, not publishers. Faculty surfaces are
**web-only** by design.

### 6.1 How "my studies" and "my advisees" are determined

This is the question most likely to be asked.

- A study belongs to a faculty member when the faculty account's **email
  matches the adviser's email** (`LOWER(advisers.email) = LOWER(user.email)`),
  **or** when the faculty member is the record's creator.
- "My Students" = authors of studies advised by this faculty member, grouped by
  author, with a study count and last activity.
- On submit, `ensure_adviser_for_email()` **provisions the adviser row** from the
  signed-in account, so a first-time submitter still gets linked.
- Consequence to admit honestly: if an adviser has no email, advisee linking
  does not work. Only one adviser email is seeded in the pilot.

### 6.2 Dashboard

- KPIs: advisees, my studies, programs, reviews, published.
- Every KPI card is clickable and opens its page.
- Recent faculty activity.

### 6.3 My Theses

| Function | Rule |
|---|---|
| List | All statuses for studies they advise or created. |
| Status filters | Draft / approved / published / archived. |
| View | Opens the shared thesis detail. |
| Edit | **Only their own submissions, and only while `draft`.** |
| Delete | **Only their own drafts.** Confirmation required. |
| Blocked | Cannot edit another faculty member's study; cannot edit once approved; cannot change status. |

The server strips `status`, `pdf_url`, `adviser_id`, `co_adviser_id`, and
`review_notes` from a faculty update payload. So even a crafted request cannot
escalate.

### 6.4 Submit / Edit form

Required: title, abstract, research type, program, academic year, at least one
author, at least one category, adviser (auto, read-only), PDF.

- Status is forced to `draft`.
- Duplicate guard: normalized title match → `409` with candidates; title +
  abstract → `exact_title_and_abstract`. Faculty can confirm and proceed.
- The manuscript file is the **last field** on the form.
- A save on a returned draft counts as the **resubmission** and is recorded in
  the audit log.

### 6.5 My Students

- Searchable advisee roster: name, program, study count, last activity.
- Tapping a student opens a dialog listing that student's studies.
- Identity-first layout because one student can have more than one study.

### 6.6 Programs

- Advised studies grouped by CEIT program.
- Expand a program to see its studies.

### 6.7 Analytics

- Status and research-type breakdown.
- Program and academic-year breakdown.
- Scoped to the faculty member's advised studies only.

### 6.8 Settings

- Profile, copy session token, change password, logout.

### 6.9 What faculty cannot do

- Approve, publish, archive, restore, or purge.
- Bulk import, user management, taxonomy management (except creating an author,
  which is allowed for faculty), audit logs, global analytics.
- Access `/admin/*`.
- Use the repository/student screens — the router redirects them to their
  dashboard. They can still open a shared `/thesis/:id` detail.
- Use the native phone app.

---

## 7. Admin — every function

Admins own governance, data quality, and operations.

### 7.1 Dashboard

- Real KPIs (published studies, programs, users, searches).
- Repository analytics summary.
- Recent activity across submissions, reviews, and imports.
- Quick management links.

### 7.2 Thesis Management

| Function | Detail |
|---|---|
| Searchable table | Filters by status; search by title/author/etc. |
| Per-row actions | View, edit, delete draft, purge (break-glass), status change. |
| Bulk actions | `POST /api/theses/bulk-status` — approve/publish/archive many at once, with `updated` and `skipped` lists. |
| Status control | Only admin can move `draft → approved → published → archived`, and reverse. |
| Delete | Only drafts. Published/accessioned records are **retained** → `409`, archive instead. |
| Purge | Admin-only, requires re-entering the password and a recorded reason; writes an audit tombstone. |

Reviewer notes are internal: the public list and public detail strip
`review_notes` and the `reviews` array.

### 7.3 Add / Edit Thesis

- Full metadata, ordered authors, adviser (admin chooses, required), multiple
  categories, keywords, PDF.
- Create saves a **draft**; publication is a separate decision. Never say
  "Add Thesis publishes immediately."
- Duplicate dialog with "proceed anyway."
- Editing a PDF keeps `thesis_files` in sync so `file_count` and `has_pdf` agree.

### 7.4 Bulk Import

Pipeline:

```
CSV + PDFs → validate → preview per-row errors → confirm
           → background worker → drafts → per-row report
```

- Downloadable CSV template.
- Two inputs: metadata CSV and PDF manuscripts.
- Preview before committing.
- Runs in the background; the screen polls progress. One batch at a time so OCR
  and embedding do not fight for CPU.
- Imported records land as **drafts**; the admin publishes afterwards.
- Idempotent: re-running the same batch skips existing records instead of
  duplicating.
- State lives in `import_jobs`, so a server restart does not lose a job.

### 7.5 Programs & Tags (taxonomy)

- Programs, academic years, categories, advisers.
- **Usage-aware delete:** deleting a program/year in use returns `409` with the
  study count and deletes nothing (`ON DELETE RESTRICT`).
- Deleting a category removes only the tag; studies remain.
- Academic years can be set inactive instead of deleted.
- Tapping a program/year/category opens its study list.

### 7.6 Users

- List with role filter, search.
- Create user with any role (`student`, `faculty`, `admin`).
- Edit username, email, role.
- Activate / deactivate.
- Guards: **cannot deactivate yourself**; **cannot remove your own admin
  role**. Deactivation is reversible and blocks every protected request
  immediately, while preserving the user's studies and history.

### 7.7 Activity & Logs

Three views:

1. **Activity** — submissions, reviews, import batches.
2. **Searches** — top queries with the keyword/semantic split and result counts.
3. **Security** — the append-only `security_audit_log`: sign-ins, failed and
   throttled sign-ins, password changes, user changes, thesis changes, taxonomy
   edits, imports, index backfills. Stores actor, action, target, IP, user agent,
   time. Never passwords, tokens, or query strings.

### 7.8 Analytics

- Status donut.
- Research-type donut.
- Program bars.
- Academic-year columns.
- Top searches.

### 7.9 Settings

- Account and password.
- AI / semantic index status: chunk count, model name, guarded rebuild.
- Honest system status; no fake global toggles.

### 7.10 What admin cannot do

- Deactivate their own account or demote themselves from admin.
- Hard-delete a retained record without the explicit purge action.
- Bypass the lifecycle transition table.

---

## 8. Permission matrix

| Capability | Student | Faculty | Admin |
|---|:---:|:---:|:---:|
| Register self | ✅ (student only) | — | — |
| Sign in / change own password | ✅ | ✅ | ✅ |
| Browse published repository | ✅ | — (redirected) | — (redirected) |
| Open shared thesis detail | ✅ | ✅ | ✅ |
| Keyword / semantic search UI | ✅ | ❌ | ❌ |
| Read PDF (published) | ✅ | ✅ | ✅ |
| Save / history / recent searches | ✅ | ❌ | ❌ |
| Create study | ❌ | ✅ (draft) | ✅ (draft) |
| Edit study | ❌ | own drafts only | ✅ |
| Delete study | ❌ | own drafts only | drafts only |
| Change status | ❌ | ❌ | ✅ |
| Approve / publish / archive | ❌ | ❌ | ✅ |
| Purge retained record | ❌ | ❌ | ✅ (reason + password) |
| Bulk import | ❌ | ❌ | ✅ |
| Manage taxonomy | ❌ | create author only | ✅ |
| Manage users | ❌ | ❌ | ✅ |
| Audit log | ❌ | ❌ | ✅ |
| Analytics | own saved only | advised studies | whole repository |
| Native phone app | ✅ | ❌ | ❌ |

---

## 9. Numbers to keep exact

| Fact | Value |
|---|---|
| Physical tables | **21 = 18 domain + 3 operational** |
| Operational tables | `thesis_reviews`, `import_jobs`, `security_audit_log` |
| Foreign keys | **27** (23 domain + 4 operational; FKs are relationships, not tables) |
| API operations | **75** (frozen contract) |
| Published records | **19** (all Capstone) |
| Authors / advisers / programs | **58 / 9 / 3** |
| Embedding chunks | **462** |
| Model | `all-MiniLM-L6-v2`, **384 dimensions** |
| Chunking | 200 words, 50 overlap, max 200 chunks |
| Keyword retrieval | hit@1 6/10, hit@3 6/10, MRR 0.60, ~10 ms |
| Semantic retrieval | hit@1 8/10, hit@3 9/10, MRR 0.85, ~32 ms |
| Semantic-only wins | 3 of 10; keyword-only wins 0 |
| Login throttle | 5 failures / 15 minutes |
| Similarity floor | 0.35 |
| Frontend tests | **619 passing across 58 files** (latest recorded run) |
| Preflight | **11/11 PASS** |
| Web app / API | `tr1tech.github.io/CScholar` / `cscholar-api.onrender.com` |

> **Account count:** snapshots disagree — 26 (1 admin, 7 faculty, 18 students) on
> Nov 28, **31 (1 admin, 7 faculty, 23 students)** on Nov 29 including Lab 5
> test accounts, and **34 (1 admin, 7 faculty, 26 students)** on Dec 2 after
> three students signed up. Quote 34 for the live database, or re-check
> `GET /api/users` the day before. Do not guess.
>
> **Test count:** older notes say 536 or 366. The latest recorded run is **619**
> across 58 files. Use 619 and say "latest recorded run."

---

## 10. Search and "AI" — the honest explanation

**Keyword mode.** Case-insensitive `ILIKE` over title, abstract, keyword terms,
author names, and adviser names, combined with filters. Fast and predictable.
Weak under paraphrase because it needs literal overlap.

**Semantic mode.** Embed the query with the same model, then for each published
thesis take its **nearest chunk** (`DISTINCT ON (t.id)` ordered by cosine
distance), rank theses by `1 - (embedding <=> query)`, return top *k* (1–20).
HNSW index with `vector_cosine_ops`; `hnsw.ef_search = 100` per session.

**Why both.** Keyword wins on exact names ("Vistal" returns the adviser's four
studies). Semantic wins on meaning ("detecting cars on the road" → the YOLO
study). Neither replaces the other, so the user toggles.

**Recommendations.** Content-based, not learned:

1. Anchor = the account's **last viewed or saved** study (`saved_theses` /
   `thesis_views`). The client sends no history.
2. Rank nearest published studies by the anchor's **lead chunk** (lowest
   embedding id = title + abstract).
3. Saved anchors weight 2.0, viewed 1.0.
4. Similarity floor **0.35**; remaining slots filled with newest published
   studies labelled "New."
5. Each impression writes a `recommendation_logs` row.

**Say "semantic similarity ranks the nearest published studies," never "the AI
understands you."** It is a sentence embedder, not a generative model. It never
writes an abstract or invents a citation.

---

## 11. Security mechanics (quick recall)

| Control | Implementation |
|---|---|
| Passwords | bcrypt hash, never plaintext |
| Sessions | JWT HS256, 24-hour expiry |
| Revocation | Token carries an HMAC fingerprint of the password hash; changing the password invalidates older tokens |
| Authorization | `login_required` / `admin_required` + per-route role checks; `is_active` rechecked every protected request |
| Throttling | 5 failed attempts / 15 minutes → `429` |
| Headers | `nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, restrictive `Permissions-Policy` |
| PDFs | Token required; unpublished PDFs restricted to staff and the submitter |
| Email privacy | Anonymous `/api/authors` and `/api/advisers` omit email; admins receive it |
| Audit | Append-only; actor, action, target, IP, time; no secrets or query strings |
| Request logs | Method, path, status, duration, user, role; query strings excluded because PDF URLs carry `?token=` |

---

## 12. Rapid-fire Q&A

**"Walk me through a student's journey."**
Register (always student) → sign in → dashboard with recommendations → Research
with keyword or semantic mode and filters → open a study → read the PDF → save
it → return later on any device and the saved list and history are there.

**"Walk me through a faculty submission."**
Sign in on web → Submit → title, abstract, type, program, year, authors,
categories, PDF → adviser is pre-filled and read-only → save as draft →
duplicate warning if the title matches → admin reviews → approve → publish.
Faculty can still edit it only while it is a draft.

**"Walk me through an admin publishing."**
Thesis Management → filter drafts → open the record → check metadata and PDF →
approve → publish. Each step writes a `thesis_reviews` row. Bulk status can do
many at once with `updated` and `skipped` feedback.

**"How do you prove nothing goes public unreviewed?"**
Both entry paths create drafts. Only an admin can move `draft → approved →
published`. The public list filters to published. Detail and PDF return 404 for
unpublished records. `thesis_reviews` has one row per decision.

**"Can a student see a draft by guessing the URL?"**
No. 404, not 403 — the API does not confirm the record exists.

**"Why can't faculty publish?"**
Separation of duties. Faculty contribute and advise; the admin owns the
institutional record. It also matches how the college actually reviews studies.

**"How does a faculty member see advisees?"**
Adviser email match. On submit the system provisions the adviser row from the
account, so the linking exists. Honest limit: advisers without an email do not
link, and only one adviser email is seeded in the pilot.

**"What happens when you delete a program?"**
`409` with the study count; nothing is deleted. Categories remove only the tag.
Years can be set inactive.

**"What's the difference between delete and purge?"**
Delete only works on drafts. A retained record (ever published or accessioned)
must be archived. Purge is the admin-only break-glass destroy, requires the
password and a recorded reason, and leaves an audit tombstone.

**"Is this machine learning on the user?"**
No. The only model is the sentence embedder. Personalization is one anchor row
on the account — one bookmark row and one view row per study.

**"What isn't finished?"**
People/adviser pages, semantic search UI inside the faculty/admin shells,
embedding-based near-duplicate detection, and scheduled cleanup of abandoned
import staging folders. Scoped for the capstone, not hidden gaps.

---

## 13. Fifteen-minute rehearsal script

1. **Opening (30 s):** one catalog, three roles, two search modes, controlled
   publishing.
2. **Student (4 min):** keyword `library` → semantic `detecting cars on the
   road` → keyword `Vistal` → open study → PDF → save → history.
3. **Faculty (3 min):** dashboard KPIs → My Theses → My Students → Programs →
   Analytics. State that editing is own-drafts-only.
4. **Admin (5 min):** dashboard → Thesis Management status filters → Bulk Import
   pipeline (do not run it) → Activity & Logs → Programs delete refusal →
   Analytics → purge/retention explanation.
5. **Close (30 s):** 19 records, 462 chunks, semantic hit@3 9/10 vs keyword 6/10,
   next step is corpus growth and blind evaluation.

---

## 14. Traps that cost points

| Do not say | Say instead |
|---|---|
| "Students can upload." | Faculty and admins create; students are read-only. |
| "Add Thesis publishes immediately." | It saves a draft; an admin approves and publishes. |
| "99% accurate." | hit@3 9/10 on ten labeled queries, 19 records. |
| "The AI understands and recommends." | Semantic similarity ranks the nearest published studies. |
| "Personalized to your interests." | Anchored on the last viewed or saved study. |
| "It learns over time." | It ranks content similarity; there is no learned user profile. |
| "All CEIT studies." | 19 complete records with PDFs and metadata, growing. |
| "We have 16 tables." | 18 domain + 3 operational = 21. |
| "Production-ready." | Pilot build with a 19-record corpus. |
| "ChatGPT for theses." | Sentence embeddings plus pgvector, not a generative model. |
| "Faculty can publish." | Only admins approve, publish, or archive. |

Also avoid em dashes in on-screen copy (project convention): use a colon,
period, or comma.
