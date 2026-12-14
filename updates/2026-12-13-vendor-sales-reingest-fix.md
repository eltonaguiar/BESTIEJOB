# vendor-sales re-ingest fix (#67)

Root cause of the recurring `board-invariants` red (`vendor-sales 6>5`): the six
ServiceNow sales rows removed in #65 never left `inbox/`. They lived in stale
`hermes-desktop--*.md` and `ats--*.md` submissions, and two paths re-published
them every day:

1. **The inbox merger re-accepted them.** `tools/jobs_merge_inbox.py` rejects
   marketing/sales titles via its `EXCL` list, but that list has no "sales
   executive" / "sales director", so a `Sales Director - CRM Sales` at
   ServiceNow sailed through and back into `README.md`.
2. **The self-heal could not prune them.** `scripts/normalize_board.py` removed
   the rows from `README.md` + `jobs.json` every hourly run, but pruned inbox
   rows by matching `[title](url)` markdown links while inbox files store the URL
   bare in a table cell — so the source rows survived and the next merge re-added
   them (the daily LinkedIn sweep's `--apply` merge).

## Fix

- `scripts/board_invariants.py`: extract `is_vendor_sales(company, title)` so the
  audit, the inbox guard and the merger share one definition of the rule.
- `tools/jobs_merge_inbox.py`: reject vendor-sales rows at ingest using that
  shared predicate, mirroring `scripts/check_inbox.py`.
- `scripts/normalize_board.py`: match bare cell URLs (not only `[title](url)`) when
  pruning inbox, and sync the "N live postings" header after `jobs.json` is pruned.
- Purged the six rows from `README.md`, `jobs.json` and the eight inbox files that
  still held them (10 source rows), keeping every legitimate listing and both
  baselines unchanged.
- `tests/test_vendor_sales_guard.py`: regression tests for the classifier and the
  bare-URL inbox prune.

Verified: `scripts/board_invariants.py` now reports `vendor-sales 0`, `errors=0`,
"no kind grew", PASS.
