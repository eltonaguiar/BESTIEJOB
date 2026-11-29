# Archive

Historical files moved out of the repository root on 2026-11-29 so the root file
list is short enough to scan without scrolling. Nothing here is part of the live
site or the current job board.

Reference material that used to sit in the root (`AGENCIES.md`, `DEPLOYMENT.md`, `ELTON_APPLY_KIT.md`, `JOB_AGGREGATOR_FINDINGS.md`, `JOB_SOURCES_STATUS.md`, `AUTONOMOUS_SCAN.md`, `MERGE_CONFLICT_GUIDE.md`) now lives in [docs/](../docs/).

**Live entry points**

- [Live job board](https://eltonaguiar.github.io/BESTIEJOB/)
- [README.md](../README.md) — current job tables (rewritten by the hourly scan)
- [FRESH_JOBS.md](../FRESH_JOBS.md) — every live posting the scan collected
- [jobs.json](../jobs.json) — the machine-readable feed
- [docs/](../docs/) — job-search playbooks and reference material

## Folders

| Folder | What it holds |
|---|---|
| [agent-prompts/](agent-prompts/) | Superseded agent prompt sheets and hand-offs: `CLINE_JOB.MD`, `CONTINUE_JOB.MD`, `Claude_JOB.MD`, `KIMI_JOB.MD`, plus the older duplicate `AGENT-RUNBOOK (2).md` (the live runbook is [AGENT-RUNBOOK.md](../AGENT-RUNBOOK.md)). |
| [joblessons/](joblessons/) | Per-run lesson logs (`JOBLESSONS_*`), 2026-11-08 → 2026-11-25. One file per scan hour/day recording what the run learned. |
| [readme-backups/](readme-backups/) | `README.BAK_*` full-README snapshots, plus the `README.DEDUPE_*`, `README.MIRRORS_*`, `README.NONCANADA_*`, `README.PRUNED_*` and `README.UNDATED_*` row-removal logs. |
| [reports/](reports/) | One-off harvest and research write-ups: `Platform-Jobs-*`, `ROUNDS_HARVEST_*`, `SUCCESS_PACK_*`, `SERVICENOW_DEV_PACKAGE_*`, `ServiceNow-Jobs-Copilot-*`, and the dated repo write-ups moved in on 2026-11-29 (`BOARD_*_2026-11-18.md`, `Buffy-*`, `JobHunter-*`, `ENHANCEMENT_SUMMARY.md`, `BESTIEJOB_IMPROVEMENTS_*`, `JOB_SITES_CANADA_*`). |
| [snapshots/](snapshots/) | Superseded static dumps: `jobs-past-7-days-v*.html`, `jobs_past_7_days*.json`, and the old ATS discovery / kit artifacts. Also the superseded `jobs_master.json`, the 2026-11-02 `OTHER_JOBS.md` aggregator dump, and `gx10.log`. |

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
