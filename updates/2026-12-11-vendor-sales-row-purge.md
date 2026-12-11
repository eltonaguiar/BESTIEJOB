# 2026-12-11 — clear the vendor-sales ratchet and the last clock-dated row

## What was broken

`board invariants` was red on `main` (run 48796682361, 2026-12-11T13:54Z):

```
vendor-sales               error     6
clock-date                 error     1
errors=7 warnings=5
ratchet against board_invariants_baseline.json: vendor-sales 6>5
```

The board's own rule (README, and `scripts/board_invariants.py` lines 85-98) excludes
"sales/exec role at the product vendor". Six ServiceNow sales postings were still
published, so the per-kind ratchet (`reports/board_invariants_baseline.json`, recorded
2026-11-14) failed because that kind cannot grow past 5.

The seventh error was a `clock-date` row: `Manager, Tableau` (Salesforce, Workday
`JR371573`) carried `postedDate == scrapedAt == 2026-12-11T12:18:22.629Z`. The README
defines `postedDate` as the date the **source** shows, so a value equal to the scan
clock is fabricated.

## What changed

- Removed six vendor-sales rows from `README.md` (Solution Sales Executive Moveworks x3,
  Sales Director CRM Sales, Sr Solution Sales Executive CRM (CPQ) x2) and six matching
  objects from `jobs.json`, matched with the audit's own `VENDOR_CO` / `SALES_TITLE` /
  `ENG_TITLE` rules rather than by line number. `jobs.json` was edited by brace-matched
  block deletion so its existing formatting is preserved (a JSON round-trip is not
  byte-identical against this file and would have rewritten 1.7 MB).
- Corrected the counts the removal invalidated: `jobs.json` `meta.total` 2141 -> 2135,
  `meta.primaryCounts.servicenow` 661 -> 655, and the README header claim
  "2,141 live postings" -> "2,135 live postings". That also clears the
  `count-disagreement` warning the edit itself would have created.
- Ran the repo's existing `scripts/resolve_clock_dates.py --apply`. It asks the posting
  instead of the board: Workday's own JSON answers `postedOn 2026-12-11`, so the row is
  re-dated from `ats-json` and no longer equals `scrapedAt`. No README row was removed by
  that tool, and it wrote its report to `reports/clock_dates_2026-12-11.json`.

The commit carries `[allow-readme-removals]` because the `README job-row guard` refuses a
net loss above 3 rows; that token is the guard's designed escape hatch for an intentional
deletion.

## Verification

`python scripts/board_invariants.py` in a clean worktree of `origin/main` (8031914a),
before and after:

| check | before | after |
|---|---|---|
| vendor-sales | 6 | 0 |
| clock-date | 1 | 0 |
| errors / warnings | 7 / 5 | 0 / 5 |
| ratchet | `vendor-sales 6>5` FAIL | `no kind grew` PASS |

`README job-row guard` was also dispatched on `main` before the change and passed
(run 48796686780), so the guard is only reacting to the deletion this PR intends.
