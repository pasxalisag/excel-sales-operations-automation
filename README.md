# Sales Operations Automation in Excel

A sales coordinator receives a new ERP export each month and keeps delivery notes on individual order lines. This workbook combines the files, preserves those notes and checks the totals before publishing sales. To add a month, place one file in the import folder and select **Data → Refresh All**.

**Excel · Power Query (M) · Dynamic arrays · Python regression tests**

[Run the demo](#run-the-demo) · [Explore the reports](#explore-the-reports) · [Review the code](#how-it-works) · [Check performance](#performance)

[![Sales dashboard for January through April 2025 showing €6,193.60 in net sales, 24 orders, 333 units and READY status](docs/images/01-executive-dashboard.png)](docs/images/01-executive-dashboard.png)

## Run the demo

1. Download and extract the entire repository. Open [Sales_Operations_V2.xlsx](Sales_Operations_V2.xlsx) locally in Excel for Windows. Use Microsoft 365 with Power Query and support for `TEXTBEFORE`, `FILTER`, `MAP`, `HSTACK` and `TAKE`. Python is optional.
2. Keep the workbook beside the `data` folder. After recalculation, confirm that `Config!B3` points to [data/sales_v2](data/sales_v2). Customer and product files are in [data/master](data/master).
3. Select **Data → Refresh All** and wait for completion. If the refresh fails, Excel may still display saved figures. Resolve the error and refresh successfully before using the report.
4. Check **Dashboard** for **14/14** quality checks, **4/4** reconciliation checks and **READY**. Set all three filters on **Sales** to **All** to compare the full sample.

| Sample period | Order lines | Orders | Units | Net sales | Average order value |
|---|---:|---:|---:|---:|---:|
| Jan–Apr 2025 | 48 | 24 | 333 | €6,193.60 | €258.07 |

All records are fictional. April repeats January’s products, quantities and prices with new dates and IDs to test monthly expansion. The sample cannot demonstrate seasonal trends.

### Test a new month

In a disposable copy, move `Sales_2025_04.txt` outside the import folder and refresh. The dashboard should show January–March, **18 orders**, **251 units** and **€4,901.25**. Return the file and refresh again. The fourth bar and the totals above should return without editing formulas or chart ranges.

For future months, follow the [seven-column sample](data/sales_v2/Sales_2025_01.txt). Use one UTF-8 tab-delimited `Sales_*.txt` file per month. Keep line IDs unique and stable across refreshes.

## Explore the reports

### Filter sales by channel

On **Sales**, select **Pharmacy** under Sales Channel and leave Customer and Category set to **All**. The report narrows to 22 lines across 11 orders, with **144 units and €2,537.80 in net sales**. Each line identifies its source file. Select the image to inspect all 16 columns.

[![Filtered sales report with Pharmacy selected, order-level detail and source filenames](docs/images/02-interactive-sales-report.png)](docs/images/02-interactive-sales-report.png)

### Reconcile the full dataset

The **Data Quality** sheet checks the entire import even when the Sales view is filtered. In the clean sample, all 14 checks pass and the difference between source and report is zero for each of the four metrics.

[![Data quality results and matching source and report totals for lines, orders, units and net sales](docs/images/03-data-quality-reconciliation.png)](docs/images/03-data-quality-reconciliation.png)

### Investigate exceptions

**Deliberate error test.** A quantity of zero on line `SO-202501-005-01` blocks publication. The **Exceptions** sheet identifies the file, field and invalid value. Four warnings flag two notes sharing one ID, one missing ID and one unmatched ID.

[![One critical quantity error and four note warnings, with affected IDs and source details](docs/images/04-exception-handling.png)](docs/images/04-exception-handling.png)

Correct the quantity in the sales export. Update the **Notes** table in Excel, keeping one row per `LineID`. Refresh and confirm **READY**. The [operator tests](docs/v2-guide.md#reproduce-the-excel-tests) cover warnings, blocking and recovery.

## How it works

The workbook uses [18 Power Query definitions](power_query/v2/queries) and one Excel output table, `tblResults`, on the **Data** sheet.

| Stage | Responsibility |
|---|---|
| [Import and enrichment](power_query/v2/queries/fnProcessSales.pq) | Join monthly sales to customer and product records. Attach valid notes by line ID so they survive changes in row order. |
| [Quality gate](power_query/v2/queries/fnQualityGate.pq) | Apply the [14 rules](power_query/v2/queries/cfg_QualityRules.pq). Critical failures block sales. Warnings remain visible for review. |
| [Reconciliation](power_query/v2/queries/fnReconcile.pq) | Compare order lines, distinct orders, units and net sales. Revenue uses quantity × net unit price in cents ÷ 100. |
| [Reporting](power_query/v2/queries/rpt_Results.pq) | Combine sales, quality, exceptions, reconciliation and status records. The dashboard requires a ready sales status, sales rows and four passing reconciliation checks. |

### Verify the sample and exported code

From the repository root, run these commands with Python 3.10+ and the standard library.

```powershell
python scripts/check_v2.py
python scripts/export_m_v2.py --check
```

The [five regression tests](scripts/check_v2.py) calculate expected results from the fixed four-month inputs. Adding a fifth file changes that baseline. The [exporter](scripts/export_m_v2.py) checks the saved workbook’s M code against the exported source. Test Excel refresh, formulas and charts separately using the [V2 guide](docs/v2-guide.md).

## Performance

These manual **Refresh All** measurements cover the integrated Power Query pipeline **before the final dashboard was added**. Each mean uses three runs on the development machine.

| Sales lines | Mean refresh time |
|---:|---:|
| 1,000 | 6.0 s |
| 10,000 | 25.0 s |
| 100,000 | 218.3 s |

The 100,000-line case reconciled all four metrics but exceeded the 120-second target. See the [benchmark setup, individual runs and limitations](docs/performance-optimization.md) before comparing hardware or planning larger imports.

## Earlier version

[Sales_Operations.xlsx](Sales_Operations.xlsx) uses [data/sales](data/sales) with January and February only. Its baseline is **24 lines, 12 orders, 165 units and €3,059.50**. Keep the V1 March refresh test separate from the V2 sample.

[V1 guide](docs/v1-guide.md) · [Original requirements](docs/requirements.md) · [Master data checks](docs/master-data.md)
