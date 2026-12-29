# V2 architecture and operator tests

## Source contract

The workbook resolves SalesFolderPath from Config!B3. [cfg_Settings](../power_query/v2/queries/cfg_Settings.pq) reads the selected folder and its sibling master directory. Keep both in the same data directory. V1 and V2 share the masters, so use a separate project copy for destructive tests.

[fnReadSales](../power_query/v2/queries/fnReadSales.pq) selects visible Sales_*.txt files directly inside the folder. Use UTF-8, tabs and a header row. The importer retains the source filename. The filename convention alone does not enforce the accounting period.

| Column | Input rule |
|---|---|
| LineID | Unique across files and stable across refreshes. The Notes table uses this key. |
| OrderID | Required. Multiple lines may share an order. |
| OrderDate | Calendar date in YYYY-MM-DD format. |
| CustomerID, ProductID | Required text keys matching Customers.txt and Products.txt. Preserve leading zeros and avoid surrounding spaces. |
| Quantity, UnitNetCents | Positive whole numbers written as digits. Prices exclude VAT. |

[fnReadMaster](../power_query/v2/queries/fnReadMaster.pq) trims master values and rejects empty tables, blank keys and duplicate keys. Missing files or required columns can stop refresh. After an import error, resolve the source issue and refresh successfully before using any displayed results.

## From input to dashboard

1. [fnProcessSales](../power_query/v2/queries/fnProcessSales.pq) reads sales and both masters. [fnEnrichSales](../power_query/v2/queries/fnEnrichSales.pq) uses left joins to retain unmatched sales for investigation.
2. Three validators emit lists of issues. [cfg_QualityRules](../power_query/v2/queries/cfg_QualityRules.pq) supplies names, severities, sources and fields. [fnQualitySummary](../power_query/v2/queries/fnQualitySummary.pq) counts affected rows per rule and rejects unregistered issue labels.
3. [fnQualityGate](../power_query/v2/queries/fnQualityGate.pq) requires sales rows, recognized severities, at least one critical rule and PASS on every critical rule. With no notes, note checks can show NO DATA without blocking sales.
4. [fnExceptionReport](../power_query/v2/queries/fnExceptionReport.pq) emits one row per issue on each affected record. Only valid notes join the report. [fnPrepareReport](../power_query/v2/queries/fnPrepareReport.pq) returns 16 sales fields or an empty sales table when blocked.
5. [fnReconcile](../power_query/v2/queries/fnReconcile.pq) compares source and report counts, distinct orders, units and net sales. Net sales equal quantity times net unit cents divided by 100. The difference is report minus source, rounded to four decimal places. Standard prices never determine revenue.
6. [rpt_Results](../power_query/v2/queries/rpt_Results.pq) combines five ReportType values in Data → tblResults. The clean sample has 48 SALES, 14 QUALITY, zero EXCEPTIONS, four RECONCILIATION and one STATUS row. Filter by ReportType before aggregating.

**Publication has two checks.** Power Query sets SalesStatus from the quality gate. The dashboard also requires one READY status, at least one sales row and four passing reconciliation results. Inspect Data Quality for BLOCKED or ERROR even when the quality gate itself passed. A failed refresh can leave a previous snapshot visible.

## Rule coverage

| Validator | Critical | Warning |
|---|---|---|
| [Sales](../power_query/v2/queries/fnValidateSales.pq) | Duplicate LineID, missing LineID, missing required IDs, invalid quantity, invalid unit price, invalid order date | None |
| [Masters](../power_query/v2/queries/fnValidateMasters.pq) | Missing customer or product reference | Inactive customer, inactive product, invalid standard price |
| [Notes](../power_query/v2/queries/fnValidateNotes.pq) | None | Missing, duplicate or unmatched LineID |

Master checks count sales lines affected by the lookup. Notes checks count nonempty note rows. Two notes with one valid ID therefore cause two duplicate warnings and neither note is attached.

## Reproduce the Excel tests

Use a disposable project copy. Wait for Refresh All after each input change. Begin with the original note and reset filters to All.

| Sequence | Action | Expected result |
|---|---|---|
| 1 | Refresh the four-month sample. | 48 lines, 24 orders, 333 units, €6,193.60, READY. |
| 2 | Move April outside data/sales_v2. | 36 lines, 18 orders, 251 units, €4,901.25. |
| 3 | On the three-month sample, select Pharmacy in Sales. | 16 lines, 8 orders, 107 units and €1,949.15. Reset filters. |
| 4 | Add SO-999999-999-99 and Unknown ID test to Notes. | One warning, 13/14 PASS, 4/4 reconciled, READY. |
| 5 | Keep that note. In January change Quantity on SO-202501-005-01 from 3 to 0. | One critical and one warning, 12/14 PASS, reconciliation blocked. Sales and charts show no sales values. |
| 6 | Restore 3 and delete the test note row. | READY, all four charts restored, 14/14 and 4/4 PASS. |
| 7 | Restore April and refresh. | Four monthly bars and the totals in step 1. Confirm the original note appears once. |

The three-month warning, blocking and recovery checks were performed in Excel during development. The four-month sample was checked after the directory split. Repeat the sequence after changing queries or chart references.

## Maintain the source

Edit M in the workbook, save and close it. The [full section](../power_query/v2/Section1.m) preserves declarations. Each .pq file holds the expression for one query. Editing a snapshot does not change Excel.

```powershell
python scripts/export_m_v2.py --list
python scripts/export_m_v2.py
python scripts/export_m_v2.py --check
python scripts/check_v2.py
```

Review obsolete .pq names after a rename. The exporter stops when it finds unexpected files. The five Python regression tests use fixed January–April controls. A fifth export changes the baseline and should be tested separately. The source checks do not read Excel formulas, Notes or cached dashboard results.

## Reuse in a Power Query codebook

Start with [fnIsMissing](../power_query/v2/queries/fnIsMissing.pq) and [fnIsPositiveInteger](../power_query/v2/queries/fnIsPositiveInteger.pq) for input validation. Reuse fnReadMaster with a settings record and a declared key. Pair fnQualityGate with tests for zero sales, unknown severity and missing critical rules. Keep the five report types and workbook-specific joins in the case study.
