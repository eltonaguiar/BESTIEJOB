#!/bin/bash
# safe_push.sh — Push-only exponential backoff (for workflows that already add+commit)
# Usage: bash .github/scripts/safe_push.sh [remote_url]
#
# Handles: pull --rebase before push, exponential backoff on failure,
# GH013 racing-tip retry, verify remote has head before exit 0.
# Designed for GitHub Actions where many workflows push to main concurrently.
set -uo pipefail

MAX_RETRIES=8
BUDGET_SEC="${SAFE_PUSH_BUDGET_SEC:-270}"
DEADLINE=$(( $(date +%s) + BUDGET_SEC ))
INITIAL_BACKOFF=3
MAX_BACKOFF_SLEEP=60
GIT_NET_TIMEOUT=90

TARGET_BRANCH="${SAFE_PUSH_BRANCH:-${GITHUB_REF_NAME:-main}}"

# --- Mass-delete guard (stale-index protection) ---
MASS_DELETE_LIMIT="${SAFE_PUSH_MAX_DELETIONS:-15}"
_DELETED=$(git diff --cached --name-only --diff-filter=D 2>/dev/null | wc -l | tr -d ' ')
if [ "${_DELETED:-0}" -gt "$MASS_DELETE_LIMIT" ] && [ "${SAFE_PUSH_ALLOW_MASS_DELETE:-0}" != "1" ]; then
    echo "::error::refusing to push $_DELETED staged deletions (limit $MASS_DELETE_LIMIT)." >&2
    echo "If the deletions are intentional, re-run with SAFE_PUSH_ALLOW_MASS_DELETE=1." >&2
    git diff --cached --name-only --diff-filter=D | head -20 >&2
    exit 3
fi

# --- Early exit: nothing to push ---
LOCAL_HEAD=$(git rev-parse HEAD 2>/dev/null || echo "")
REMOTE_HEAD=$(git rev-parse origin/main 2>/dev/null || echo "")
if [ -n "$LOCAL_HEAD" ] && [ "$LOCAL_HEAD" = "$REMOTE_HEAD" ]; then
    echo "Nothing to push — local HEAD matches origin/$TARGET_BRANCH"
    exit 0
fi

# --- Token auth (inject GH_PAT if present for push access) ---
_TOKEN="${TOKEN_FOR_PUSH:-${GH_PAT:-}}"
if [ -z "${REMOTE_URL:-}" ] && [ -n "$_TOKEN" ] && [ -n "${GITHUB_REPOSITORY:-}" ]; then
    git remote set-url origin "https://x-access-token:${_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" 2>/dev/null || true
fi

_sanitize() {
    if [ -n "$_TOKEN" ]; then
        sed "s/${_TOKEN}/***TOKEN***/g"
    else
        cat
    fi
}

# Shallow repos: deepen once so pull --rebase works
_SHALLOW_FILE="$(git rev-parse --git-dir 2>/dev/null)/shallow"
if [ -f "$_SHALLOW_FILE" ]; then
    echo "  (shallow repo — deepening history for pull/rebase)"
    timeout "${GIT_NET_TIMEOUT}" git fetch --no-recurse-submodules --filter=blob:none --deepen=150 origin "$TARGET_BRANCH" 2>&1 | _sanitize || true
fi

backoff=$INITIAL_BACKOFF
for attempt in $(seq 1 $MAX_RETRIES); do
    if [ "$(date +%s)" -ge "$DEADLINE" ]; then
        echo "ERROR: push budget of ${BUDGET_SEC}s exhausted after $((attempt-1)) attempt(s)"
        exit 1
    fi
    echo "=== Push attempt $attempt/$MAX_RETRIES ==="

    # Stash unstaged/untracked before rebase (prevents "cannot pull with rebase: You have unstaged changes")
    STASHED=false
    if ! git diff --quiet HEAD 2>/dev/null || [ -n "$(git ls-files --others --exclude-standard 2>/dev/null)" ]; then
        if git stash push --include-untracked --quiet -m "safe_push-pre-rebase-$$" 2>/dev/null; then
            STASHED=true
        fi
    fi

    # Pull latest before push — rebase keeps history linear
    timeout "${GIT_NET_TIMEOUT}" git pull --rebase --autostash --no-recurse-submodules -X theirs origin "$TARGET_BRANCH" 2>&1 | _sanitize || {
        echo "Rebase failed on attempt $attempt, trying merge fallback..."
        git rebase --abort 2>/dev/null || true
        timeout "${GIT_NET_TIMEOUT}" git pull --no-rebase --allow-unrelated-histories --no-recurse-submodules -X ours origin "$TARGET_BRANCH" 2>&1 | _sanitize || echo "WARNING: Merge pull also failed on attempt $attempt"
    }

    # Restore stashed changes (best-effort)
    if [ "$STASHED" = true ]; then
        if ! git stash pop --quiet 2>/dev/null; then
            git stash drop --quiet 2>/dev/null || true
            git reset --hard HEAD --quiet 2>/dev/null || true
            git clean -fd --quiet 2>/dev/null || true
        fi
    fi

    # Check if we're already up to date after pull
    LOCAL_HEAD=$(git rev-parse HEAD 2>/dev/null || echo "")
    REMOTE_HEAD=$(git rev-parse origin/main 2>/dev/null || echo "")
    if [ -n "$LOCAL_HEAD" ] && [ "$LOCAL_HEAD" = "$REMOTE_HEAD" ]; then
        echo "Already up to date after pull — nothing to push"
        exit 0
    fi

    # Attempt push
    push_output=""
    push_rc=0
    push_output=$(timeout "${GIT_NET_TIMEOUT}" git push origin HEAD:"$TARGET_BRANCH" 2>&1) || push_rc=$?
    echo "$push_output" | _sanitize

    if [ $push_rc -eq 0 ]; then
        echo "Pushed successfully on attempt $attempt"
        exit 0
    fi

    # Transient ref-lock race — retry with fresh pull+rebase
    if echo "$push_output" | grep -qiE "cannot lock ref|remote rejected.*(is at|non-fast-forward|fetch first)"; then
        jitter=$((RANDOM % 8 + 5))
        wait_time=$((backoff + jitter))
        [ "$wait_time" -gt "$MAX_BACKOFF_SLEEP" ] && wait_time=$MAX_BACKOFF_SLEEP
        echo "Push failed on attempt $attempt (ref-lock race), backoff ${wait_time}s..."
        sleep $wait_time
        backoff=$((backoff * 2))
        continue
    fi

    # Fatal auth errors — no retry
    if echo "$push_output" | grep -qiE "HTTP 403|HTTP 401|Authentication failed|Permission denied|could not read Username|invalid credentials|bad credentials"; then
        echo "ERROR: Authentication/permission failure — aborting"
        exit 1
    fi

    # GH013 racing tip — only "Cannot force-push" violation, retry
    if echo "$push_output" | grep -qiE "GH013|push declined due to repository rule"; then
        _violations=$(echo "$push_output" | sed -n 's/^remote: - //p')
        if [ -n "$_violations" ] && ! echo "$_violations" | grep -viq "cannot force-push"; then
            jitter=$((RANDOM % 8 + 5))
            wait_time=$((backoff + jitter))
            [ "$wait_time" -gt "$MAX_BACKOFF_SLEEP" ] && wait_time=$MAX_BACKOFF_SLEEP
            echo "Push declined as force-push (racing tip), backoff ${wait_time}s then rebasing..."
            sleep "$wait_time"
            backoff=$((backoff * 2))
            continue
        fi
    fi

    # Permanent server-side rejection — fail fast
    if echo "$push_output" | grep -qiE "pre-receive hook declined|push declined due to|protected branch|GH[0-9]{3}|refusing to (allow|update)"; then
        echo "ERROR: Push permanently rejected by remote"
        echo "$push_output" | tail -10
        exit 1
    fi

    jitter=$((RANDOM % 4))
    wait_time=$((backoff + jitter))
    [ "$wait_time" -gt "$MAX_BACKOFF_SLEEP" ] && wait_time=$MAX_BACKOFF_SLEEP
    echo "Push failed on attempt $attempt, backing off ${wait_time}s..."
    sleep $wait_time
    backoff=$((backoff * 2))
done

echo "ERROR: All $MAX_RETRIES push attempts failed"
exit 1
