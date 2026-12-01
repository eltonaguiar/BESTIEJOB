# BESTIEJOB feed-to-Pages verification — 2026-12-01

Read-only check of the live feed, the build path, and the GitHub Pages output.

## Verdict

`jobs.json` **does** feed GitHub Pages. `jobs_from_gh.json` **does not**, and it is stale. They are not the same feed.

## Measured

| Surface | Value |
|---|---|
| `jobs.json` generatedAt | `2026-12-01T06:14:28Z` |
| `jobs.json` rows | **4,723** |
| `jobs.json` source mix | linkedin 241, adzuna 250, workday 18, smartrecruiters 9, greenhouse 6, remoteok 4, remotive 4, jobicy 2 |
| `public/jobs-data.json` on main | 4,195 rows, generated `2026-12-01T06:16:33Z` |
| Live `jobs-data.json` | 4,195 rows, generated `2026-12-01T05:44:48Z` |
| Live `jobs.json` | 4,723 rows |
| `jobs_from_gh.json` | **3,302 rows, generated 2026-11-07T07:10:35Z** |
| `jobs_from_gh` URLs absent from `jobs.json` | 1,650 (628 Canada/remote + SN/SF-ish) |

## Build path

- `.github/workflows/pages.yml` builds `public/` with `python3 tools/build_site.py` and deploys `public` to Pages.
- `tools/build_site.py::jobs_json_rows()` reads `jobs.json`; `rows()` merges those rows with README rows, then applies the applied-jobs skip, dead-URL blocklist, listing-page filter and identity dedupe.
- That is why 4,723 feed rows become 4,195 rendered rows. The delta is filtering, not a silently dropped feed.
- `pages.yml` triggers on `jobs.json`, `README.md`, `public/**`, `tools/build_site.py`, and the workflow file, plus an hourly `35 * * * *` run. The live page lagging the 06:16 feed is expected until the 06:35 deploy completes.

## What is actually wrong

1. **`jobs_from_gh.json` is stale.** Its `generatedAt` is 2026-11-07, 24 days before the 06:14 `jobs.json`. It is not a live feed.
2. **`jobs_from_gh.json` is not wired to Pages.** `build_site.py` does not read it. The only consumer is `scripts/referral_harvest.py` (`--input jobs_from_gh.json`), which writes `jobs_with_referral.json`; that file is not part of the Pages build. If this feed is supposed to reach the board, the merge step is missing; if it is a one-off research artifact, it should be archived so it stops looking like a live feed.
3. **`board.html` is 404 on Pages.** The file exists at the repo root, but the Pages artifact is `public/`; the root file is not deployed. Either publish it under `public/` or remove any link to `/board.html`.
4. **The live page can lag one hourly cycle.** `jobs-data.json` on main is 06:16, live is 05:44. The `pages.yml` schedule is at `:35`; verify after 06:35 before declaring the deploy stale. A green deploy is not proof the page is current.

## Safe next actions

- Confirm the 06:35 Pages run went green and the live `generatedAt` advances to the 06:16 build.
- Decide the status of `jobs_from_gh.json`: merge it into `jobs.json` on a schedule, or move it to `archive/` and stop treating it as a feed.
- Fix the `board.html` link/path or remove it from navigation.
- Add a feed assertion to the Pages build: `jobs.json` rows > 0, `jobs-data.json` count within the expected filter delta, and `generatedAt` newer than the previous deploy. A green deploy alone does not catch a stale feed.
