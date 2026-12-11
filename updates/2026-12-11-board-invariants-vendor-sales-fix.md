# BESTIEJOB board-invariants vendor-sales fix (2026-12-11)

## What was broken
The `board-invariants.yml` workflow failed on the `board_invariants.py` ratchet:
`vendor-sales 6>5`. The baseline (`reports/board_invariants_baseline.json`, recorded
2026-11-14) holds `vendor-sales: 5`; six rows that violated the board's published
rule — "vendor sales titles and a job *at* the product vendor are excluded" — were
present in `README.md`, pushing the count past the ratchet.

The six offending rows were all ServiceNow sales/exec roles:
- `Solution Sales Executive, Moveworks` (ServiceNow)
- `Sales Director - CRM Sales` (ServiceNow)
- `Solution Sales Executive - Moveworks` (ServiceNow) × 2
- `Sr Solution Sales Executive CRM (CPQ)` (ServiceNow) × 2

## What changed
Removed all six vendor-sales rows from `README.md` (net −6 rows). These roles are
exactly what the board's own rules exclude, so the correct fix is removal, not a
baseline bump (which would have silently legalised the violation).

Note: `clock-date` (1) and `location-ambiguous` (5) findings remain, but both are at
or below their recorded baselines, so they do not fail the gate.

## How verified
- `python scripts/board_invariants.py --repo .` → `PASS: the published board satisfies its own rules.`
- Ratchet line: `ratchet against board_invariants_baseline.json: no kind grew`

## Commit
Requires the `[allow-readme-removals]` override in the commit message because the
`readme_job_row_guard.py` net-loss limit is 3 and this is an intended 6-row removal.
