# Excel sales operations automation

A sales coordinator receives monthly exports and maintains delivery notes by hand. This Excel workbook joins the files, checks customer and product references, and compares the published sales report with the input. All records are synthetic.

| January–February 2025 | Order lines | Orders | Units | Net sales |
|---|---:|---:|---:|---:|
| Source and saved report | 24 | 12 | 165 | €3,059.50 |

## Run the sample

1. Download and extract the entire project. Keep [Sales_Operations.xlsx](Sales_Operations.xlsx) beside the [data](data) folder. Open it locally in Excel for Windows with Power Query and TEXTBEFORE support.
2. Check Config!B3 after calculation. The named cell SalesFolderPath should end in `data\sales`. The two tab-separated master files live in [data/master](data/master).
3. Select **Data → Refresh All** and wait for completion. Verify READY in Config, 14 PASS in Data Quality, CLEAR in Exceptions and four matched metrics in Reconciliation. Stale values can remain visible after a failed refresh.
4. To prove that the workbook reads fresh data, copy [March](data/refresh_test/Sales_2025_03.txt) into [data/sales](data/sales) once and refresh. Expect **36 lines, 18 orders, 251 units and €4,901.25**. Remove the copy and refresh to restore the baseline.

## What happens when the source changes?

Order SO-202501-004 contains two lines. Only line 02 carries “Confirm delivery date”. Add a second note for that same LineID in the Notes table and refresh. The report should leave the ambiguous note blank, flag both note rows and keep the order total at €420.20. Remove the added row and refresh.

| Control | What the operator sees |
|---|---|
| 8 critical checks | Duplicate or missing line keys, missing required IDs, invalid quantities, unit prices or dates, and missing customer or product references block sales publication. |
| 6 warnings | Inactive customers or products, invalid standard prices and three note checks surface issues while valid sales remain visible. |
| Reconciliation | Source and report are compared on lines, distinct orders, units and net sales. The dashboard requires readiness and a passing reconciliation. |

For a blocking test in a disposable copy, replace C-002 in the customer master with an unused key. Refresh and check Missing Customer Reference and BLOCKED. Restore the original key, refresh and check all four metrics again.

## Source and verification

- [Requirements](docs/requirements.md) and [master data checks](docs/master-data.md) describe the workflow and recovery cases.
- Python is optional for Excel. Run `python scripts/check.py` from the repository root to verify the synthetic sales inputs independently. Use `python scripts/sample.py` only in a disposable copy to regenerate the monthly exports.
- After saving a workbook change, run `python scripts/export_m.py` to regenerate the M snapshot, then `python scripts/export_m.py --check` to compare it with the workbook. The exporter expects this six-sheet, 50-query version and normalizes whitespace at line ends. Update the inventory checks if the design changes. The script reads the Excel file without changing it.
- Run `test_QualityRuleRegistry` and `test_ExceptionRegression` in Excel after changing rules. Review the failing metric or record before publishing. The Python checks do not execute Power Query.

## Implementation and limits

[Section1.m](power_query/Section1.m) is a source snapshot of all 50 embedded Power Query definitions. Excel reads the embedded queries. Editing the snapshot alone does not update the workbook. The registry ctl_QualityRules supplies checks to the quality report and exceptions. ctl_SalesReady requires a nonempty sales source, valid severities and a passing set of critical checks. Test queries run separately.

Use the seven input columns shown in the [January file](data/sales/Sales_2025_01.txt). Prices use whole cents. Keep a single copy of each sales file in the import folder and preserve LineID across refreshes.

**Performance limitation.** First refreshes took several minutes in development, even on this small sample. Verify the results after a full refresh on the target machine. No throughput guarantee is implied.
