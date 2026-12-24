# Excel sales operations automation

A sales coordinator receives one ERP export per month and records delivery notes against individual order lines. [Sales_Operations_V2.xlsx](Sales_Operations_V2.xlsx) combines the exports, checks customer and product references, and reconciles the results before showing sales on the dashboard. All data is fictional.

**Example decision.** A note with an unknown line ID creates a warning. A zero quantity blocks the sales report. The Exceptions sheet identifies the offending field and value so the operator can correct the source and refresh again.

## Run the four-month demo

1. Download and extract the whole project. Open the V2 workbook locally in Excel for Windows. Use a Microsoft 365 installation with Power Query and modern functions including TEXTBEFORE, FILTER, MAP, HSTACK and TAKE. Python is optional.
2. Keep the workbook beside the data folder. After recalculation, confirm that Config!B3 (SalesFolderPath) points to the local [data/sales_v2](data/sales_v2) directory. The [master files](data/master) are shared with V1.
3. Select **Data → Refresh All** and wait for completion. If Excel reports a refresh error, discard the displayed totals until a successful refresh. Saved values can remain visible.
4. On Dashboard, check **14/14 quality checks**, **4/4 reconciliation checks** and **READY**. Reset all three Sales filters to **All** before comparing totals.

| January–April 2025 | Lines | Orders | Units | Net sales | Average order |
|---|---:|---:|---:|---:|---:|
| V2 sample | 48 | 24 | 333 | €6,193.60 | €258.07 |

April repeats January's products, quantities and prices with April dates and fresh IDs. This tests automatic month expansion. The sample is unsuitable for estimating seasonal trends.

## Explore the report

| Sheet | What to do |
|---|---|
| Dashboard | Review monthly sales, category totals, channel share and the top five customers. Use the bottom links to open the reports. |
| Sales | Combine customer, channel and category filters. Sales, distinct orders and units follow the selected lines. |
| Data Quality | Find failed rules and compare source and report totals for lines, orders, units and net sales. |
| Exceptions | Locate a rejected quantity or a note that did not match a sale. One line can generate multiple exceptions. |
| Notes | Enter one note per LineID. The sample note belongs to SO-202501-004-02. Keep manual edits out of the Data output. |

**Try a refresh in a disposable copy.** Move Sales_2025_04.txt outside the import folder and refresh. Check for 36 lines, 18 orders, 251 units and €4,901.25. Return the file and refresh to restore the four-month totals. For another month, use a unique Sales_*.txt export with the same seven headers and stable line IDs.

## Implementation and verification

[18 Power Query definitions](power_query/v2/queries) produce a single Excel table. The dashboard reads separate sales, quality, exceptions, reconciliation and status records from that table. See the [architecture and operator tests](docs/v2-guide.md) for the controls and recovery steps.

Run these commands from the repository root with Python 3.10+ and the standard library.

```powershell
python scripts/check_v2.py
python scripts/export_m_v2.py --check
```

The first command verifies the fixed four-month source sample. The second compares the saved workbook's M code with the exported files. Verify Excel refresh, dashboard formulas and charts in Excel.

[Performance measurements](docs/performance-optimization.md) include a 10,000-line case averaging 25 seconds and a 100,000-line case averaging 218.3 seconds on the development machine. Both measurements predate the final dashboard.

## Earlier version

[Sales_Operations.xlsx](Sales_Operations.xlsx) uses [data/sales](data/sales) with January and February only. Its baseline is **24 lines, 12 orders, 165 units and €3,059.50**. The [V1 instructions](docs/v1-guide.md), [original requirements](docs/requirements.md) and [master data tests](docs/master-data.md) apply to that version. Keep its March refresh test separate from the V2 demo.
