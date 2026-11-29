"""The signed-in account's own saved studies, history and recent searches.

Every endpoint here is scoped to the caller's token: the account id comes from
`request.state.current_user`, never from the path or body, so one student can
never read or write another student's rows.

Storage is the owner-approved account state (2026-11-29): bookmarks live in
`ceit_repo.saved_theses`, reading history in `ceit_repo.thesis_views`, and
recent searches are read from the existing `ceit_repo.search_logs`, which the
search endpoints already write.
"""

from fastapi import APIRouter, Body, Depends, HTTPException, Query, Request

from .. import models as db
from ..auth import login_required
from ..schemas import AccountStateImportRequest

router = APIRouter()

#: Shared ceiling: the Library shows at most this many history rows.
HISTORY_LIMIT = 200


def _visible_thesis(thesis_id, user):
    """The study, when this account may see it — else 404 (never 403).

    Same rule as the detail route: the public repository is published-only,
    while staff and the submitting account may open their own drafts. A 404
    keeps the existence of an unpublished record private.
    """
    if thesis_id <= 0:
        raise HTTPException(status_code=404, detail="Thesis not found")
    thesis = db.get_thesis_by_id(thesis_id)
    if not thesis:
        raise HTTPException(status_code=404, detail="Thesis not found")
    if thesis.get("status") != "published" and not db.user_can_view_unpublished(
        thesis, user
    ):
        raise HTTPException(status_code=404, detail="Thesis not found")
    return thesis


def _saved_payload(user_id):
    ids = db.list_saved_thesis_ids(user_id)
    return {"ids": ids, "count": len(ids)}


# ── Saved studies ──────────────────────────────────────────────────────────


@router.get(
    "/api/me/saved-theses",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def list_saved_theses(request: Request):
    """This account's bookmarked study ids, newest save first."""
    return _saved_payload(request.state.current_user["id"])


@router.post(
    "/api/me/saved-theses/{thesis_id}",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def save_thesis(thesis_id: int, request: Request):
    """Bookmark one study. Saving twice is idempotent."""
    user = request.state.current_user
    _visible_thesis(thesis_id, user)
    db.add_saved_thesis(user["id"], thesis_id)
    return {"saved": True, **_saved_payload(user["id"])}


@router.delete(
    "/api/me/saved-theses/{thesis_id}",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def unsave_thesis(thesis_id: int, request: Request):
    """Remove one bookmark. Removing an absent bookmark is a no-op."""
    user = request.state.current_user
    db.remove_saved_thesis(user["id"], thesis_id)
    return {"saved": False, **_saved_payload(user["id"])}


@router.delete(
    "/api/me/saved-theses",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def clear_saved_theses(request: Request):
    """Remove every bookmark on this account."""
    user = request.state.current_user
    db.clear_saved_theses(user["id"])
    return _saved_payload(user["id"])


# ── Reading history ────────────────────────────────────────────────────────


def _history_payload(user_id, limit=HISTORY_LIMIT):
    items = db.list_thesis_views(user_id, limit=limit)
    return {"items": items, "count": len(items)}


@router.get(
    "/api/me/history",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def list_history(
    request: Request,
    limit: int = Query(HISTORY_LIMIT),
):
    """This account's reading history, newest open first."""
    if limit is None or not 1 <= limit <= HISTORY_LIMIT:
        raise HTTPException(
            status_code=400, detail=f"limit must be between 1 and {HISTORY_LIMIT}"
        )
    return _history_payload(request.state.current_user["id"], limit=limit)


@router.post(
    "/api/me/history/{thesis_id}",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def record_history(thesis_id: int, request: Request):
    """Record one open. Reopening moves the study to the front, no duplicate."""
    user = request.state.current_user
    _visible_thesis(thesis_id, user)
    item = db.record_thesis_view(user["id"], thesis_id)
    if item is None:
        raise HTTPException(status_code=404, detail="Thesis not found")
    return {"item": item, "count": len(db.list_thesis_views(user["id"]))}


@router.delete(
    "/api/me/history/{thesis_id}",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def remove_history(thesis_id: int, request: Request):
    """Forget one study from this account's history."""
    user = request.state.current_user
    db.remove_thesis_view(user["id"], thesis_id)
    return _history_payload(user["id"])


@router.delete(
    "/api/me/history",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def clear_history(request: Request):
    """Clear this account's reading history."""
    user = request.state.current_user
    db.clear_thesis_views(user["id"])
    return _history_payload(user["id"])


# ── Recent searches ────────────────────────────────────────────────────────


def _search_payload(user_id, limit=6):
    rows = db.list_recent_searches(user_id, limit=limit)
    queries = [row["query"] for row in rows]
    return {"queries": queries, "items": rows, "count": len(queries)}


@router.get(
    "/api/me/recent-searches",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def recent_searches(request: Request, limit: int = Query(6)):
    """This account's distinct recent queries, newest first."""
    if limit is None or not 1 <= limit <= 20:
        raise HTTPException(status_code=400, detail="limit must be between 1 and 20")
    return _search_payload(request.state.current_user["id"], limit=limit)


@router.delete(
    "/api/me/recent-searches",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def forget_search(
    request: Request,
    query: str | None = Query(
        default=None,
        description="Delete this one query. Omit to clear the whole list.",
    ),
):
    """Forget one recent query, or all of them when no `query` is given.

    These rows live in `search_logs`, so deleting them removes the account's
    own search rows; other accounts and the aggregate counts are untouched.
    """
    user = request.state.current_user
    if query is None:
        db.clear_recent_searches(user["id"])
    else:
        if not query.strip():
            raise HTTPException(status_code=400, detail="Query cannot be blank")
        db.remove_recent_search(user["id"], query)
    return _search_payload(user["id"])


# ── One-time import of the legacy device lists ─────────────────────────────


@router.post(
    "/api/me/state/import",
    dependencies=[Depends(login_required)],
    tags=["Account"],
)
def import_state(
    request: Request,
    payload: AccountStateImportRequest = Body(default=None),
):
    """Merge the lists previously kept on a device into this account.

    Idempotent, so a retry after a dropped response is safe. Missing or
    non-visible studies are skipped instead of failing the whole import.
    """
    user = request.state.current_user
    saved_ids = payload.saved_ids if payload else None
    history = payload.history if payload else None
    result = db.import_account_state(
        user["id"],
        saved_ids=saved_ids or [],
        history=[
            {"thesis_id": entry.thesis_id, "opened_at": entry.opened_at}
            for entry in (history or [])
        ],
    )
    return {
        "saved_ids": result["saved_ids"],
        "saved_count": len(result["saved_ids"]),
        "history": result["history"],
        "history_count": len(result["history"]),
    }
