"""Regression tests for the vendor-sales re-ingest (BESTIEJOB #67).

The six ServiceNow sales rows removed in #65 came back on 2026-12-12 because two
paths disagreed:

  * tools/jobs_merge_inbox.py merged any inbox row whose title was not caught by
    its marketing-job-function EXCL list, so a "Sales Director" / "Solution Sales
    Executive" at ServiceNow reached README.md again.
  * scripts/normalize_board.py pruned inbox rows by matching `[title](url)` links
    only, but inbox files store the URL bare in a cell, so the self-heal could not
    remove the source rows and the next merge re-created them.

These tests lock both fixes.
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import board_invariants as B  # noqa: E402
import normalize_board as N  # noqa: E402


def test_vendor_sales_classifier_flags_vendor_sales_titles():
    # The exact six titles re-ingested on 2026-12-12 must be rejected.
    cases = [
        ("ServiceNow", "Solution Sales Executive, Moveworks"),
        ("ServiceNow", "Sales Director - CRM Sales"),
        ("ServiceNow", "Solution Sales Executive - Moveworks"),
        ("ServiceNow", "Sr Solution Sales Executive CRM (CPQ)"),
        ("Salesforce", "Account Executive, Manufacturing"),
        ("Salesforce", "Sales Development Representative"),
    ]
    for company, title in cases:
        assert B.is_vendor_sales(company, title), (company, title)


def test_vendor_sales_classifier_keeps_engineering_titles_at_vendor():
    cases = [
        ("ServiceNow", "ServiceNow Developer"),
        ("ServiceNow", "ServiceNow Administrator"),
        ("ServiceNow", "Solution Architect - ServiceNow"),
        ("Salesforce", "Salesforce Developer"),
        ("Salesforce", "Salesforce Solution Architect"),
        ("ServiceNow", "Sales Engineer, Platform"),  # engineer wins over sales
    ]
    for company, title in cases:
        assert not B.is_vendor_sales(company, title), (company, title)


def test_vendor_sales_classifier_ignores_sales_at_non_vendor():
    # A sales title at any other company is not the vendor-sales exclusion.
    assert not B.is_vendor_sales("Acme Corp", "Regional Sales Manager")
    assert not B.is_vendor_sales("", "Account Executive")
    assert not B.is_vendor_sales("Canadian Cancer Society", "Sales Manager")


def test_urls_in_text_matches_bare_and_markdown():
    bare = (
        "| 2026-12-03 | Sales Director - CRM Sales | ServiceNow | Toronto | "
        "https://ca.linkedin.com/jobs/view/sales-director-crm-sales-at-servicenow-4498174551 |"
    )
    link = "| 2026-12-03 | [Sales Director](https://ca.linkedin.com/jobs/view/x-1) | ServiceNow |"
    assert any("4498174551" in u for u in N._urls_in_text(bare))
    assert any("x-1" in u for u in N._urls_in_text(link))


def test_prune_inbox_removes_bare_url_row(tmp_path):
    inbox_file = tmp_path / "hermes-desktop--2026-12-04--v14.md"
    inbox_file.write_text(
        "| Posted | Role | Company | Location | URL |\n"
        "|---|---|---|---|---|\n"
        "| 2026-12-03 | Sales Director - CRM Sales | ServiceNow | Toronto, Ontario, Canada | "
        "https://ca.linkedin.com/jobs/view/sales-director-crm-sales-at-servicenow-4498174551 |\n"
        "| 2026-12-03 | ServiceNow Developer | ServiceNow | Toronto, Ontario, Canada | "
        "https://ca.linkedin.com/jobs/view/servicenow-developer-123 |\n",
        encoding="utf-8",
    )
    doomed = {
        B.normalise_url(
            "https://ca.linkedin.com/jobs/view/sales-director-crm-sales-at-servicenow-4498174551"
        )
    }
    removed = N._prune_inbox(doomed, [inbox_file])
    assert removed == 1
    text = inbox_file.read_text(encoding="utf-8")
    assert "4498174551" not in text
    assert "servicenow-developer-123" in text
