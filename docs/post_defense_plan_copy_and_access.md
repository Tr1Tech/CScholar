# Post-defense plan — copy requests and PDF access control

| Field | Value |
|---|---|
| Date | 2026-11-29 |
| Status | **Proposal only.** Nothing in this document is implemented. |
| Scope | Tasks 2 and 3 from the 2026-11-29 review: requests for a copy of a study, and control of PDF downloads |
| Schema impact | **None applied.** Phase B items below would need owner approval; the schema stays locked until then. |
| API impact | **None applied.** Endpoint names are sketches for the discussion, not a contract. |
| Defense | Out of scope for 2026-12-04; this is the post-defense backlog. |

> Read this as a decision document, not a to-do list. Every phase marked
> **Gate** needs an explicit owner decision before any code is written.

---

## 0. What exists today (the baseline these plans change)

| Fact | Where |
|---|---|
| PDF is served per thesis with a real auth check (`published`, or staff/creator for unpublished) | `backend/app/routes/auth.py` — `GET /api/theses/{thesis_id}/pdf` |
| The Flutter web client puts the **JWT in the query string** (`?token=`) | `frontend/lib/presentation/screens/thesis/thesis_detail_screen.dart` — `_openPdfInNewTab` |
| The response is an inline `FileResponse`, so the browser's PDF viewer offers Save/Download | same route |
| With object storage on, the route `307`s to a **presigned URL** the client can copy | `backend/app/services/object_store.py` — `presigned_get` |
| No per-study access level, no copy-request table, no download audit | `db/schema.sql` |
| An append-only audit table with `entity_type`, `entity_id`, `action`, `details` JSONB is available | `ceit_repo.security_audit_log` |
| Roles are fixed by a CHECK constraint: `student`, `faculty`, `admin` — a "records custodian" role **cannot** be added without a schema change | `users.role` |

Two consequences worth stating plainly:

1. Today "take a copy outside CSU" is one click: the browser viewer saves the
   PDF, and the URL itself carries a bearer token while it lives.
2. No UI control can prevent copying. Whoever can see the pixels can
   screenshot or export them. The realistic goal is **identity-bound access,
   consent, and traceability**, not prevention.

---

## 1. Task 2 — someone asks for a copy of a study

### 1.1 The model to adopt

One intake, one owner, one recorded decision.

```
requester ──► request form ──► custodian queue ──► decision ──► release / refer / deny
   (public)     (identity,       (admin account)     (recorded     (cover page,
                purpose,                             in the       citation, terms)
                declaration)                         audit log)
```

- **One owner.** The records custodian is the only person who decides. In this
  schema that person must hold the `admin` role (the role enum is locked), with
  a written internal policy naming them. Do **not** route requests to the
  thesis author or to individual faculty: it leaks contact details and produces
  inconsistent decisions.
- **One public entry point.** "Request a copy" on the thesis page, reachable
  without an account (external requesters have no login). The form captures
  thesis id, name, institution, email, purpose, format, and a declaration of
  personal/research use with no redistribution or commercial use.
- **One SLA.** e.g. five working days, stated on the page.
- **Four outcomes, all recorded:** release a copy; on-campus reading only;
  refer to the author; deny with a stated reason (embargo, unpublished record,
  personal data, duplicate request).
- **Every decision is an audit row.** `security_audit_log` already supports it:
  `action = copy_request.approved|denied|referred`, `entity_type = 'thesis'`,
  `entity_id`, `details` = requester, institution, purpose, delivery method.
  This needs no schema change and is the pilot path.

### 1.2 Phase A — pilot, no schema change (Gate 1)

| Item | Detail | Size |
|---|---|---|
| Public request page | Static form (no login) that composes a structured request; submission goes to the custodian's mailbox/queue. Keep it out of the app's auth surface. | S |
| Custodian runbook | Who decides, SLA, what a release contains (cover page with citation, terms, watermark), what a denial says. | S |
| Audit the decision | Admin action writes the `security_audit_log` row through the existing audit service. | S |
| Dedupe + status | A simple tracking sheet (outside the DB) while volume is low; the audit log is the system of record for decisions. | S |
| Public "How to request" copy | One paragraph on the repository page and in the FAQ. | S |

**Gate 1:** approve the custodian account, the SLA, and the release/denial
wording. No database change is required for this phase.

### 1.3 Phase B — proper records (Gate 2: schema approval)

Only worth doing once request volume justifies it. Proposed additions, to be
approved as a single change:

```sql
-- proposed, NOT applied
CREATE TABLE thesis_copy_requests (
    id              BIGSERIAL PRIMARY KEY,
    thesis_id       INTEGER NOT NULL REFERENCES theses(id) ON DELETE CASCADE,
    requester_name  VARCHAR(150) NOT NULL,
    requester_email VARCHAR(120) NOT NULL,
    institution     VARCHAR(200),
    purpose         TEXT NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'pending'
                      CHECK (status IN ('pending','approved','denied','referred','delivered')),
    decided_by      INTEGER REFERENCES users(id) ON DELETE SET NULL,
    decided_at      TIMESTAMPTZ,
    decision_notes  TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- access tier per study (the real control behind task 3)
ALTER TABLE theses ADD COLUMN access_level VARCHAR(20)
    NOT NULL DEFAULT 'public'
    CHECK (access_level IN ('public','campus','on_request','embargoed'));
```

Both need owner approval; the schema is locked in the meantime.

### 1.4 Acceptance criteria for task 2

- An external person can find "Request a copy", submit one, and gets an
  acknowledgement with the SLA.
- The custodian can decide without touching the database by hand.
- Every decision has an audit row naming the requester and the reason.
- A denied request never sends the file.
- No author contact details are exposed by the flow.

### 1.5 Risks / things not to do

- Do not send raw PDFs from a personal mailbox; use the repository's official
  channel and a release cover page.
- Do not promise a turnaround the custodian cannot meet.
- Do not treat "the author said yes in a chat" as the record; the decision row
  is the record.

---

## 2. Task 3 — controlling PDF downloads

### 2.1 Threat model (say this at the defense)

| Attempt | Can we stop it? |
|---|---|
| Click the viewer's Save button | Yes, by not handing the browser a downloadable PDF (in-app viewer). |
| Copy the URL and open it elsewhere | Yes, if the URL is a short-lived, single-use ticket bound to the session. |
| Screenshot / OS-level export | **No.** |
| Re-share a watermarked copy | Deterred and traceable, not prevented. |
| Bulk harvesting | Rate-limited and audited, not impossible. |

### 2.2 Phase A — harden delivery, no schema change (Gate 3)

| Item | Detail |
|---|---|
| Replace `?token=<JWT>` | `POST /api/theses/{id}/pdf-ticket` returns a 60-second, single-use nonce bound to user + thesis (+ IP where stable). The viewer loads `/api/theses/{id}/pdf?ticket=…`. Removes the token from browser history and shared links. |
| No presigned redirect to students | Proxy the bytes through the API (or issue a very short-lived signed URL bound to the ticket) so the object store never hands out a copyable link. |
| Inline only | `Content-Disposition: inline`, `Cache-Control: no-store`, `Accept-Ranges` for page seeking. |
| In-app viewer | Render pages in the app (pdf.js on web) so there is no browser toolbar to save from. Keep the OS viewer only for staff. |
| Separate reading from copying | Students get "Read"; staff/records get "Download". No download affordance for students by default. |
| Terms before first open | One modal: copyright notice, personal study only, no redistribution or commercial use. Acceptance is an audit row. |
| Audit + throttle | `thesis.pdf.viewed` per open (actor, thesis, IP, user agent); e.g. >10 opens/hour → 429 and an alert. |
| Fix the mobile share path | The OS PDF viewer shares too; use the in-app viewer on mobile as well, or state honestly that mobile copies are not prevented. |

**Gate 3:** decide whether students keep any offline copy at all. If yes, it
comes from task 2 as a watermarked, logged personal copy — not from a download
button.

### 2.3 Phase B — access tiers and watermarks (Gate 2, same approval as 1.3)

| Item | Detail |
|---|---|
| Per-study access level | `public` (copy allowed), `campus` (read-only), `on_request` (metadata public, file via task 2), `embargoed` (metadata only until a date). Enforced in the PDF route and the detail payload. |
| Watermarking | Visible: recipient name, student/staff number, date, "Personal study only — not for redistribution". Footer: "Retrieved from the CSUCC CEIT Repository". Optional per-request invisible marker in PDF metadata for tracing. |
| Deposit consent | The deposit/authorization form records what CSU may do: preserve, provide access, and (or not) release copies. Access level defaults to the consent given. |
| Copy release | Approved copies are generated from the stored PDF with the watermark, then delivered; the delivery is an audit row. |

### 2.4 Acceptance criteria for task 3

- A copied PDF URL dies after one open / 60 seconds and is useless in another
  session.
- Opening a PDF produces an audit row.
- A student cannot reach a Download/Save control in the app, and the delivered
  bytes carry a watermark when a copy is approved.
- An `on_request` study returns no file bytes without an approved request.
- Bulk opens are throttled and visible in the audit trail.
- The defense script says "deterrence and traceability", never "impossible to
  copy".

### 2.5 Risks / things not to do

- Do not claim DRM. It is not achievable in a browser and the claim will not
  survive one screenshot.
- Do not disable right-click or the keyboard as a "control"; it only breaks
  accessibility.
- Do not cache PDFs in a shared/CDN cache for restricted studies.
- Do not keep the JWT in URLs "because it works"; that is the current leak.

---

## 3. Sequencing and effort

| Order | Item | Needs owner decision | Rough size |
|---|---|---|---|
| 1 | Task 2 Phase A: request page + custodian runbook + audit | Gate 1 | 3–5 days |
| 2 | Task 3 Phase A: ticket delivery, inline/proxy, terms, audit, throttle | Gate 3 | 5–8 days |
| 3 | Task 3 Phase B: access level + enforcement | Gate 2 (schema) | 5–8 days |
| 4 | Task 2 Phase B: `thesis_copy_requests` + custodian UI | Gate 2 (schema) | 8–12 days |
| 5 | Watermarking + release generation | Gate 3 + infra | 5–10 days |

Dependency notes: the ticket route (2) is worth doing even if nothing else
ships, because it closes the token-in-URL leak. Access levels (3) are the real
control and should land before any watermarking work.

---

## 4. Decisions the owner must make before any code

1. Who is the records custodian (an `admin` account), and what is the SLA?
2. What is the default access level for the existing corpus — 19 records, 16
   published at the 2026-11-29 snapshot — `public`, `campus`, or `on_request`?
3. May an external researcher ever receive a copy, and under what terms?
4. May a student keep an offline copy, or is reading in-app the default?
5. What goes on the watermark, and are author names/student numbers allowed on
   a released copy?
6. How long are copy requests and their decisions retained?
7. Does the deposit form give CSU the right to release copies, or only to
   provide access?

Until 1–7 are answered, Phase A items 1 and 2 can proceed; everything else
waits.

---

## 5. Explicit non-goals for this plan

- No DRM, no screenshot prevention, no client-side "locking" of the PDF.
- No new role in `users.role` (the enum is locked); the custodian is an admin.
- No change to `db/schema.sql` or `backend/api_contract.json` until Gate 2/3
  approvals.
- No change to the currently shipped saved/history account state.
