# 2026-12-10 - inbox rejects vendor-sales on the way in, with a ratchet over history

## What was broken

`Inbox submission guard` (`.github/workflows/inbox-guard.yml` -> `scripts/check_inbox.py`) validates every submission. PR
**#62** adds a vendor-sales rule to it - correct in intent, because the board excludes "a sales/exec role at the product
vendor" and `board_invariants` flags exactly those rows on the way out. But the rule as written checks the **whole** history,
and the history already contains them:

```
x inbox_opencode-job-hunt--2026-11-10--v183.md:24: '[Commercial Account Executive, Agentforce & D360](https://ca' at 'Salesforce'
x inbox_opencode-job-hunt--2026-11-10--v183.md:26: '[Senior CRM Account Executive](https://ca.linkedin.com/jobs/' at 'ServiceNow'
…
##[error]Process completed with exit code 1.
```

Measured on main: **62** vendor-sales rows across the 595 inbox files. So merging #62 unchanged would fail the guard on
every `inbox/**` push, forever, until decades of history were rewritten.

The obvious "fix" - delete the 62 rows - is wrong. The inbox is the record of what an agent submitted; the guard exists
because the merger used to drop rows *silently*. Deleting history to satisfy a new gate repeats that mistake with extra steps.

## What changed

`scripts/check_inbox.py` now carries the rule **as a ratchet**:

- `check_file()` returns a third list, `vendor_sales` hits, separately from hard errors (structure, dates, URLs still fail
  outright).
- The count is compared against `config/inbox_vendor_sales_baseline.json`. Growth is a failure; equality passes and prints the
  number.
- `--update-baseline` rewrites that file, lowering it as history is cleaned.

```
$ python3 scripts/check_inbox.py
inbox: 595 files, 25177 rows (24959 dated, 218 undated)
vendor-sales rows in inbox: 62 (baseline 62)
OK: every submission is well-formed (undated rows are allowed and are skipped by the merger)
```

## How it was verified

Both directions, not just the happy path:

| scenario | baseline | result |
|---|---|---|
| current history | 62 | exit 0, `vendor-sales rows in inbox: 62 (baseline 62)` |
| ratchet regression (baseline lowered to 5) | 5 | exit 1, `vendor-sales grew from 5 to 62; reject these rows at submission` |
| `--update-baseline` from 0 | written | exit 0, `baseline updated: vendor_sales=62` |

A gate that cannot fail is not a gate, hence the deliberately-lowered-baseline row.

## Not done

The 62 historic rows are still on the board's input path. The ratchet stops the count growing; it does not drain it. Draining
means deciding, row by row, whether to keep the submission record - a judgement call, not a mechanical purge.
