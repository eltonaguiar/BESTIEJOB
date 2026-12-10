"""Keep the README's auto-scan "N live postings" claim equal to the board.

The claim drifted from launch: it was last written by one-off round-8
scripts (``apply_round8.py``, ``fix_counts_r8.py``) and nothing has maintained
it since, so it drifts every time rows age out, are purged, or a sweep adds
more.

The number is the *board* total (jobs.json), not the number of rows printed in
README.md: the block says "full list in FRESH_JOBS.md" and shows only a window
of rows, so counting README rows understates the board. board_invariants audits
the claim against jobs.json for the same reason.

Usage:  python3 scripts/sync_readme_counts.py [--check]
        --check exits 1 if the header is stale (CI-friendly, writes nothing)
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "tools"))

from board_invariants import (  # noqa: E402
    COUNT_RE,
    COUNT_SCAN_BOLD_RE,
    parse_readme,
)

README = ROOT / "README.md"
JOBS = ROOT / "jobs.json"


def board_total() -> tuple[int | None, str | None]:
    """Rows the board actually holds, plus its scan stamp (both optional)."""
    if not JOBS.exists():
        return None, None
    payload = json.loads(JOBS.read_text(encoding="utf-8"))
    if isinstance(payload, dict):
        jobs = payload.get("jobs", [])
        stamp = (payload.get("meta") or {}).get("scrapedAt")
    else:
        jobs, stamp = payload, None
    return len(jobs), (stamp if isinstance(stamp, str) else None)


def main(argv: list[str]) -> int:
    check_only = "--check" in argv
    rows, claimed = parse_readme(README)
    total, stamp = board_total()
    actual = total if total is not None else len(rows)
    if claimed == actual:
        print(f"header already correct: {actual} live postings")
        return 0
    if check_only:
        print(
            f"header is stale: claims {claimed}, board holds {actual} "
            f"(run scripts/sync_readme_counts.py)",
            file=sys.stderr,
        )
        return 1
    text = README.read_text(encoding="utf-8")
    new_text = COUNT_RE.sub(f"**{actual:,} live postings**", text, count=1)
    if new_text == text:
        # Current header form: "**Scan: <iso>** · 1,234 live postings from 6
        # public sources". Rewrite the number in place (and refresh the scan
        # stamp when jobs.json carries one) so the sentence survives.
        def repl(m: "re.Match[str]") -> str:
            head, old_stamp, sep, _num, tail = m.groups()
            return f"{head}{stamp or old_stamp}{sep}{actual:,}{tail}"

        new_text = COUNT_SCAN_BOLD_RE.sub(repl, text, count=1)
    if new_text == text:
        print("header count line not found — nothing rewritten", file=sys.stderr)
        return 0
    README.write_text(new_text, encoding="utf-8")
    print(f"header count {claimed} -> {actual} live postings")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
