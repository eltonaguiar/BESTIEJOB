# Archive

Historical files moved out of the repository root on 2026-11-29 so the root file
list is short enough to scan without scrolling. Nothing here is part of the live
site or the current job board.

**Live entry points**

- [Live job board](https://eltonaguiar.github.io/BESTIEJOB/)
- [README.md](../README.md) — current job tables (rewritten by the hourly scan)
- [FRESH_JOBS.md](../FRESH_JOBS.md) — every live posting the scan collected
- [jobs.json](../jobs.json) — the machine-readable feed
- [docs/](../docs/) — job-search playbooks and reference material

## Folders

| Folder | What it holds |
|---|---|
| [joblessons/](joblessons/) | Per-run lesson logs (`JOBLESSONS_*`), 2026-11-08 → 2026-11-25. One file per scan hour/day recording what the run learned. |
| [readme-backups/](readme-backups/) | `README.BAK_*` full-README snapshots, plus the `README.DEDUPE_*`, `README.MIRRORS_*`, `README.NONCANADA_*`, `README.PRUNED_*` and `README.UNDATED_*` row-removal logs. |
| [reports/](reports/) | One-off harvest and research write-ups: `Platform-Jobs-*`, `ROUNDS_HARVEST_*`, `SUCCESS_PACK_*`, `SERVICENOW_DEV_PACKAGE_*`, `ServiceNow-Jobs-Copilot-*`. |
| [snapshots/](snapshots/) | Superseded static dumps: `jobs-past-7-days-v*.html`, `jobs_past_7_days*.json`, and the old ATS discovery / kit artifacts. |

## How the moving parts find these files

The scan pipeline still uses these archives, so the paths are wired in:

- `tools/jobs_consolidate.py` and `tools/jobs_merge_inbox.py` **write** new
  `README.BAK_*` files into `archive/readme-backups/`.
- `scripts/semantic_dedupe.py` and `scripts/collapse_mirrors.py` **write**
  `README.DEDUPE_*` / `README.MIRRORS_*` into the same folder.
- The scrapers that dedupe against previous boards
  (`ats_fingerprint_scan.py`, `employer_sitemap_scan.py`, `linkedin_guest_scan.py`,
  `public_sector_scan.py`, `parallel_fanout_scan.py`, `today_feeds_scan.py`,
  `web_search_scan.py`) search both the root and this folder, so rows already
  archived are still deduplicated.
