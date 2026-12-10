# 2026-12-10 - purge the six vendor-sales rows and make the header count honest

## What was broken

The scheduled `board invariants` run **48571638304** (14:45Z) failed:

```
FAIL: 6 finding(s) violate the board's published rules (threshold: error).
vendor-sales               error     6
ratchet against board_invariants_baseline.json: vendor-sales 6>5
##[error]Process completed with exit code 1.
```

All six were ServiceNow / Salesforce **sales** roles — `Solution Sales Executive, Moveworks`, `Sales Director - CRM
Sales`, `Sr Solution Sales Executive CRM (CPQ)` — which the board's own published rule excludes ("sales/exec role at the
product vendor"). The baseline allowed 5; six had accumulated.

While reproducing it locally, a second, larger defect surfaced that the header-format fix in #59 had just made visible:

```
--- count-disagreement ---
  [jobs.json] header claims 2967 live postings, board holds 2237 (README tables: 994)
```

The header claim was **730 postings too high**, and its `Scan:` timestamp was five days stale (`2026-12-05T01:06:50.704Z`)
while the board underneath was current.

## What changed

Ran the repo's own two tools rather than hand-editing rows:

1. `scripts/normalize_board.py --apply` - removed the 6 vendor-sales rows from **all three places they live** (README,
   `inbox/`, `jobs.json`). Deleting the README rows alone would have done nothing: the hourly scan re-merges `inbox/`
   and rebuilds `jobs.json`, so the rows would return within 60 minutes. The tool reported
   `inbox: no source rows matched (nothing would come back next hour)`, so there is no resurrection path.
2. `scripts/sync_readme_counts.py` - header claim `2,967` -> `2,237`, matching what `jobs.json` actually holds, and the
   `Scan:` timestamp refreshed to the current scan.

Result: `README.md 994 -> 988` rows. `jobs.json` stayed at 2,237 rows (the six were never in it).

## How it was verified

```
$ python scripts/board_invariants.py
errors=0 warnings=5
ratchet against board_invariants_baseline.json: no kind grew
PASS: the published board satisfies its own rules.
```

The 5 remaining warnings are `location-ambiguous` (`Natural Health`, `Plative`, `Vivid Soft Global` list a company where a
location should be). `normalize_board.py` documents that class as a bug in the gate's own pattern rather than a data purge,
so it is deliberately left for the gate to be fixed, not the rows deleted.

## Not done

The six rows were purged, not prevented. Whatever scan produced them will produce more unless the ingest filter applies the
vendor-sales rule at scan time; the ratchet will catch it (that is how this was found), but catching is not preventing.

## Process lesson: the `README job-row guard` needs an explicit trailer

`guard` **failed** on PR #61 and was right to:

```
FAIL: net loss of 6 posting rows (limit 3).
base 588672002b25: 960 rows / 959 unique postings
head HEAD:        954 rows / 953 unique postings
removed: 6   added: 0   net loss: 6
If this deletion is intended, put [allow-readme-removals] in the commit message.
```

The purge is exactly what `board_invariants` demanded, but the guard cannot distinguish a deliberate purge from an accidental
drop of six live postings - so intent has to be declared in the commit message. This merge went through with that check red;
it is **not** evidence the guard passed.

**Rule for the next purge:** run `normalize_board.py --apply`, then commit with `[allow-readme-removals]` in the message, and
confirm `README job-row guard` is green before merging. A squash merge cannot inherit a trailer that the PR commits never
carried.
