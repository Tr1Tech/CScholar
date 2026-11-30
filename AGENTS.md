# Agent Notes

Instructions for AI coding agents working in this repository. Read this before
making changes.

## 🧊 Implementation freeze (2026-11-29)

The system is **frozen for the 2026-12-04 defense**. Do not change source,
schema, or the API surface, and do not add features.

- **Allowed:** factual documentation fixes, defense-script corrections that
  change no behaviour, running the preflight/restore, and redeploying the same
  commit.
- **Not allowed:** new endpoints, tables, columns, features, refactors,
  dependency upgrades, or "quick fixes" in the defense window.
- **A blocking defect** needs explicit owner approval, recorded in
  [`docs/freeze_20261129.md`](docs/freeze_20261129.md).
- Post-defense work is planned, not started:
  [`docs/post_defense_plan_copy_and_access.md`](docs/post_defense_plan_copy_and_access.md).

## 🖥️ Admin and faculty are web-only

The admin and faculty surfaces are desktop web screens. The phone shell and
mobile variants belong to student screens only. Do not design, build, or test
admin/faculty at phone widths, and do not add a mobile layout to those forms.

Long people and taxonomy lists (authors, advisers, categories) open in one
centered desktop dialog: a title, search, an optional filter, a checkbox or
radio list, a count, and one apply action. Never render the directory as an
inline wall of chips. On the thesis form, the adviser is required, and
categories accept more than one. Only admin chooses the adviser: on a faculty
record the adviser is the signed-in faculty member, and the field is read-only.
The manuscript file is the last field on the form.

## 🚫 Database schema is locked — never add tables

The PostgreSQL schema in [`db/schema.sql`](db/schema.sql) is the **complete and
frozen** definition of the CScholar database (21 physical tables = 18 domain
+ 3 operational: `import_jobs`, `thesis_reviews`, and `security_audit_log`).
The backend uses raw `psycopg` (v3) queries with no ORM, so there is
no model layer that should be creating tables either.

`security_audit_log` was the first owner-approved addition (2026-11-27) and is
append-only; the two per-account tables described below were the second
(2026-11-29). The schema is locked again after each addition, and no further
table or column change is approved. The optional Lab 5 `thesis_audit_log`
remains separate and is not applied to the demo.

Owner-approved 2026-11-29: `saved_theses` and `thesis_views` move bookmarks and
reading history from the device to the account (they used to live in
`SharedPreferences`, so they did not follow the student to another machine).
`db/account_state.sql` is the idempotent apply script for existing databases.
No existing table or column was altered. The schema is re-locked after this.

Hard rules:

- **Do not add, rename, drop, or alter** tables, columns, indexes, constraints,
  or enum values.
- **Do not write migrations** or emit DDL such as `CREATE TABLE`,
  `ALTER TABLE`, `DROP TABLE`, `CREATE SCHEMA`, or `Base.metadata.create_all()`.
- **Do not create** "temporary", "helper", "cache", "analytics", or "lookup"
  tables to make a feature work.
- **Do not assume new state needs a table.** Use the existing tables and
  columns; if the state is personal or UI-only, keep it on the client (for
  example `SharedPreferences`); otherwise return a clear error. The approved
  exception is the per-account state (`saved_theses`, `thesis_views`): a
  student's bookmarks and history must follow the account across devices, and
  there is no existing table that can hold them.
- **If a task genuinely cannot be done without a schema change, stop and ask
  the project owner for explicit approval.** Never make the change yourself.

This applies to every file and workflow, including "just for testing" scripts
and one-off SQL. All objects live in the `ceit_repo` schema, and queries must
use the `ceit_repo.` prefix.

Full rule: see the “Schema is locked — do not add tables” section in
[`db/README.md`](db/README.md).

## ♻️ Reuse the existing interface — never invent a second design

Every surface in CScholar already has a shared component. A new screen, tab,
or mobile/desktop variant MUST be assembled from those components. A one-off
card, row, chip, pill, dialog, sheet, or header that merely looks close is a
defect — even when it renders correctly on its own.

**This rule applies to every tech stack, not just Flutter.** If the project is
built in, migrated to, or extended with React, Vue, Angular, Svelte, plain
HTML/CSS, native iOS/Android, server-rendered templates, or anything else, the
same rule holds: use that stack's existing design-system component (`Button`,
`Card`, `Modal`, `Toast`, `EmptyState`, `DataTable`, layout shell, …). Do not
hand-roll a lookalike because it is quicker in a new file. If that stack has no
shared component for the pattern yet, add it to that stack's component library
ONCE — never inline a one-off. The Flutter inventory below is the current
implementation, not the scope of the rule.

- **Find the component before writing one.** Start from the widget the same
  concept already uses on another screen.
  - Web / admin / faculty / clay: `CScholarCard`, `ClaySurface`,
    `NeumorphButton`, `NeumorphIconButton`, `NeumorphField`, `NeumorphSelect`,
    `NeumorphSegmented`, `ClayChip`, `ThesisCard`, `ResultCard`, `RecRail`,
    `EmptyState`, `PageHeader`, `KpiCard`, `ClayNavList`, `GlassDialog` +
    `showClayDialog`, `CScholarFooter`.
  - Long people/taxonomy lists: `showSelectionDialog` (the one centered
    picker), `SelectionField` (the trigger/chip surface on a form), and
    `AdviserField` (selectable for admin, locked for faculty).
  - Thesis form: `ThesisFormSection`, `ThesisFormField`, `ThesisFormLabel`,
    `ThesisFormTwoUp`, `ThesisFileField`, `ThesisFormActions`,
    `ThesisQuietButton`, `ThesisRequiredNote`.
  - Phone student screens: `MobileThesisCard`, `MobileToast`,
    `MobileFilterSheet`, `MobileStudentScaffold`, `MobileStudentNav`,
    `EmptyState(mobile: true)`, all styles from `CScholarMobileTheme`.
  - Shells: `CScholarShell`, `StudentLayout`, `CollapsibleSidebar`.
  - Other stacks: their equivalent shared component library, used the same way.
- **Extend, never fork.** If a shared component needs an extra optional
  affordance, add it to the shared widget once with a default that leaves every
  existing call site unchanged. Do not copy-paste a private variant into one
  screen.
- **Keep the platform sets separate.** Do not shrink a desktop card into a
  phone list, and do not paste a phone card into a desktop page. Web uses the
  clay set; phone student screens use the mobile set.
- **Consistency beats novelty.** A new private `Container` with its own
  `BoxDecoration` for a card — or its equivalent in another stack — is exactly
  the mistake this rule exists to stop.
- *Done when:* a reviewer can point to the shared widget each new surface uses,
  and no new private card/row/pill/dialog component was added.

## Project layout

```
backend/    FastAPI + raw psycopg2 (Python 3.11) — no ORM
frontend/   Flutter app for web and mobile (one codebase)
db/         schema.sql, bootstrap.sql, seed.sql, logic/ — locked schema
docs/       ERD, normalization, data dictionary, traceability, plans
```

## Other repository rules

- **Never run `flutter create`** in this project; it regenerates shared files.
- `db/seed.sql` contains **fictional** demo data. Never load it into a database
  that holds real records.
- Run the relevant checks before finishing:
  - Frontend: `cd frontend && flutter analyze && flutter test`
  - Backend: `cd backend && python -m compileall app`
  - With the API and database running: `python scripts\demo_preflight.py`
- Do not delete or overwrite unrelated local changes.
