# 2026-12-02 — gap-channel sweeps were being discarded at the push step

## What was broken

`gap-channels-daily.yml` failed **39 of its last 50 runs (78%)**, 31 of the 68 BESTIEJOB failures in
the 14 days to 2026-12-02. In every failure inspected, the scrape and rebuild steps succeeded and
only `Commit and push` failed:

```
Sweep gap channels -> success
Commit and push    -> failure
! [rejected]        main -> main (non-fast-forward)
push rejected (attempt 1) — rebasing onto origin/main
error: cannot rebase: You have unstaged changes.
error: Please commit or stash them.
::error::could not push after 5 attempts
```

The retry loop called `git rebase -q origin/main` while the working tree still held unstaged
regenerated files (`sync_readme_counts.py`, `jobs_merge_inbox.py`, `build_site.py` all rewrite
tracked files without staging them). Git refuses to start a rebase in that state, so **all five
attempts failed identically** and the sweep's net-new rows were never published.

`hourly-scan.yml` does not have this defect because it uses `git pull --rebase --autostash`.

## What changed

Before each retry:

```bash
git add -A
git -c rebase.autoStash=true rebase -q origin/main
```

`git add -A` clears the unstaged state that blocked the rebase; `rebase.autoStash=true` covers
anything that appears mid-loop.

## Verification

- `python3 -c "import yaml; yaml.safe_load(open('.github/workflows/gap-channels-daily.yml'))"` parses.
- The edited block is byte-identical in structure to the rest of the step (same `set -euo pipefail`,
  same file list in the follow-up `git add`).
- Root cause is taken from the run log of `46650867182`, not inferred.

Confirmation that failures stop needs the next scheduled runs after merge; the loop still fails
loudly (`::error::could not push after 5 attempts`, exit 1) if a later conflict is real.
