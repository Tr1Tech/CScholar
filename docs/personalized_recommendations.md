# Personalized "Recommended for You"

| Field | Value |
|---|---|
| Date | 2026-11-20 (account state updated 2026-11-29) |
| Defense | 2026-12-04 |
| Status | **Built and verified** |
| Scope | Student home dashboard recommendation card |
| Schema impact | **None for the recommender itself.** The anchor now reads the owner-approved per-account tables (`saved_theses`, `thesis_views`) added 2026-11-29. |
| Model | Content-based, anchored on the student's **last action** |

## 1. What ships

The card answers one sentence: *"You viewed/saved X, so here is what is closest
to X."*

- **Anchor** = the last study the student acted on. Opening a thesis sets it to
  `viewed`; saving a thesis sets it to `saved`. Un-saving does not change it.
- Opening a different thesis **re-anchors**, so the four rows change on the next
  dashboard visit.
- The anchor lives on the **account**: `thesis_views.last_viewed_at` and
  `saved_theses.saved_at` are compared, newest wins. The client sends no
  history; the device keeps only a cache of the last action for first paint.
- No history yet → newest four published, captioned "New in the repository".

```
detail opened ──► POST /api/me/history/{id}      (account row)
save toggled  ──► POST /api/me/saved-theses/{id} (account row)
dashboard     ──► POST /api/recommendations { limit: 4 }
              ◄── { personalized, basis: 'Because you viewed "X"', items }
```

Server side, unchanged from the earlier build:

1. lead chunk of the anchor thesis (lowest-id embedding)
2. cosine rank over published theses, anchor excluded
3. straight similarity order — the same ranking the detail rail uses
4. similarity floor 0.35; leftover slots filled with newest, labelled "New"
5. one `recommendation_logs` row per thesis shown (FR-17)

The weighting code (`saved ×2`, averaged profile) is still present in the
backend but is no longer reached from the dashboard, because the UI sends a
single source. It can serve a multi-source profile later without a schema
change. Client-sent `saved_ids`/`viewed_ids` are still accepted as a fallback
for a device that has not finished the one-time import.

## 2. Where each thing lives

| Data | Storage | Notes |
|---|---|---|
| Anchor (id + viewed/saved) | account: `thesis_views` / `saved_theses` (tables 19–20) | follows the student across devices; the device caches only the last action |
| Saved theses | account: `saved_theses` (table 19) | saving also re-anchors the feed |
| Reading history | account: `thesis_views` (table 20) | one row per study; reopening moves it to the front |
| Search queries | existing `search_logs` (table 15) | written by the keyword and semantic search endpoints; read back as recent searches |
| Impressions | existing `recommendation_logs` (table 16) | the only write the recommender performs |

The 3 operational tables (`thesis_reviews`, `import_jobs`, `security_audit_log`)
are not touched by this feature.

## 3. UI behaviour

- Heading: "Recommended for You".
- Caption from the server: **Because you viewed "X"** or **Because you saved
  "X"**; "New in the repository" when there is no anchor.
- Each row: title, `Program • 81% match` at score ≥ 0.50, otherwise
  `Program • New` / `Program • Related` with a neutral pill.
- Tapping a row passes the score to the detail screen, so the match meter only
  appears when a real similarity was computed.
- Errors show "Recommendations unavailable"; an empty catalogue shows "No
  recommendations yet".
- "View All" still goes to `/repository`.

## 4. Honest limitations (say these at the defense)

- The feed is **not a learned profile**. It is content-based retrieval seeded by
  the student's last action. Say "seeded by your last action", not "trained on
  your behaviour".
- It is **per account, across devices** (since 2026-11-29). Before that it was
  per device; the API still accepts client-sent ids as a one-time fallback.
- It is the same algorithm as "Related research" on the detail page, which is a
  feature (one concept, two entry points), not a shortcut.
- `% match` is cosine similarity to the anchor study, not a probability.
- There is **no diversity pass**: rows are simply the closest first, which can
  cluster on one topic. That was a deliberate trade for a ranking that matches
  the detail rail and is trivial to explain.
- Cold start shows newest records, clearly labelled, never padded with low
  scores.
- Reading history is personal: only the account's own rows are readable, the
  student can clear them, and no admin screen lists another student's history.

## 5. Verification performed

- `flutter analyze`: clean.
- `flutter test`: **592/592**, including the account-state cases in
  `frontend/test/per_account_local_state_test.dart`,
  `reading_history_test.dart` and `recommendations_provider_test.dart`:
  bookmarks/history do not cross accounts, the cache falls back offline, and the
  one-time import guard keeps legacy lists until the server has them.
- `python -m compileall backend/app`: clean.
- `python scripts/check_api_contract.py`: 75 operations match the frozen
  contract after the owner-approved `Account` endpoints were added.
- Live API with a student token: saving then opening a study made
  `POST /api/recommendations` answer `basis: 'Because you viewed "…"'` from the
  account row, source excluded; the two test impression rows were removed after
  the run and the demo database left with zero account rows.

## 6. Files changed

| File | Change |
|---|---|
| `db/schema.sql`, `db/account_state.sql` | owner-approved `saved_theses` / `thesis_views` |
| `backend/app/routes/me.py` | `/api/me/saved-theses`, `/api/me/history`, `/api/me/recent-searches`, `/api/me/state/import` |
| `backend/app/models.py` | account-state queries, `latest_activity_anchor`, `recommend_for_profile`, `log_recommendations`, `log_search` |
| `backend/app/routes/thesis.py` | `POST /api/recommendations` now reads the account anchor |
| `backend/app/routes/embedding.py` | semantic search logs to `search_logs` |
| `backend/app/schemas.py` | `RecommendationRequest`, `AccountStateImportRequest` |
| `frontend/.../providers.dart` | account-backed saved/history/searches with a device cache and one-time import |
| `frontend/.../student_dashboard_screen.dart` | personalized card, caption, reason labels |
| `frontend/.../thesis_detail_screen.dart` | records the view on the account |
| `frontend/.../admin_settings_screen.dart` | dead recommendations toggle removed |
| Docs | `ERD.md`, `data_dictionary.md`, `normalization.md`, `requirements_traceability.md`, `qa_cheatsheet_20261204.md`, `system_context_imrad_ch1_5.md`, `AGENTS.md`, `db/README.md` |
