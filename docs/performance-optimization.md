# Refresh performance and reproducibility

## What the measurements cover

V2 consolidated the reporting pipeline from 50 to 18 Power Query definitions and retained 14 checks. The integrated workbook had one reporting output when the following Excel Refresh All timings were recorded. The dashboard and interactive Sales filters were added later.

| Sales lines | Run 1 | Run 2 | Run 3 | Mean |
|---|---:|---:|---:|---:|
| 24 | 9.5 s | 2 s | 2.5 s | 4.7 s |
| 1,000 | 10 s | 3 s | 5 s | 6 s |
| 10,000 | 25 s | 21 s | 29 s | 25 s |
| 100,000 | 220 s | 218 s | 217 s | 218.3 s |

The 100,000-line case exceeded the 120-second target. Excel reported READY, 14/14 quality checks and 4/4 matching controls. The 10,000-line case is a useful planning reference for this machine. Retest on the intended PC with representative data.

**Dashboard observation.** Adding April produced 48 sales lines and took approximately 10 seconds in a single manual run. The older V1 observation of about 240 seconds and the V2 pipeline timings cover different workbook configurations. A like-for-like end-to-end speedup has not been measured.

## Repeat the test

Close Sales_Operations_V2.xlsx. Run the [generator](../scripts/generate_benchmarks.py) from the project root using Python 3.10+.

```powershell
python scripts/generate_benchmarks.py
```

1. Open the V2-bench-* folder printed by the script next to the repository. Each case contains a workbook copy, data/master and data/sales_v2. Use --data-only to omit workbook copies and verify source totals alone.
2. The generator takes January and February from the V2 sample and generates additional March lines with seed 42. The 24-line case has no March file. The four-month sample remains unchanged.
3. Open one workbook copy at a time. Recalculate and confirm Config!B3 points inside that case. Verify the one original note for SO-202501-004-02. Run Refresh All three times and time each to completion. Record the Excel build, hardware and whether the workbook was reopened.
4. Compare the Data Quality sheet with expected.csv. Check the note appears once and record the results in timings.csv. The script does not launch Excel or record elapsed Excel time.

| Lines | Orders | Units | Net sales | Clean tblResults rows |
|---:|---:|---:|---:|---:|
| 24 | 12 | 165 | €3,059.50 | 43 |
| 1,000 | 500 | 6,421 | €123,308.90 | 1,019 |
| 10,000 | 5,000 | 64,579 | €1,226,234.60 | 10,019 |
| 100,000 | 50,000 | 650,047 | €12,274,319.80 | 100,019 |

## Historical development measurements

- Intel Core i7-6700HQ
- 16 GB RAM
- SSD storage
- Excel for Windows
- 24 sales lines
- 12 orders
- 8 customers
- 5 products
- 1 manual note

### Individual stages at 24 lines

| Processing stage | First refresh | Second refresh |
|---|---:|---:|
| Sales import | 4.0 s | 1.0 s |
| Sales and master counts | 3.5 s | 0.5 s |
| Two left joins | 3.5 s | 1.0 s |
| Six sales checks | 3.5 s | 0.5 s |
| Eleven quality checks | 10.0 s | 1.0 s |
| Three joins and fourteen checks | 9.5 s | 1.0 s |
| Quality summary | 9.5 s | 1.0 s |
| Quality gate | 10.0 s | 1.5 s |

### Quality gate only

| Version | First refresh | Second refresh |
|---|---:|---:|
| V1 | 206.0 s | 20.0 s |
| V2 | 10.0 s | 1.5 s |
| Observed reduction | 95.1% | 92.5% |

### Functional validation

| Test scenario | Expected | Result |
|---|---|---|
| Clean dataset | READY | PASS |
| Invalid quantities | BLOCKED | PASS |
| Inactive products | READY | PASS |
| Inactive product warnings | 24 | PASS |
| Duplicate notes | 2 warnings | PASS |
| Missing note ID | 1 warning | PASS |
| Unmatched note ID | 1 warning | PASS |

### Measurement scope

Measurements were collected manually on a small synthetic
dataset. First refresh refers to refresh after reopening
Excel. Second refresh refers to the subsequent execution.

Intermediate benchmarks produce different output shapes.
The quality gate comparison covers individual query refreshes,
not complete workbook refresh times.

### Second development checkpoint

The reporting functions have been implemented and tested
individually using the original synthetic dataset.

### Additional performance benchmarks

| Processing stage | First refresh | Second refresh |
|---|---:|---:|
| Exception report | 9.5 s | 1.0 s |
| Sales report | 9.5 s | 1.0 s |
| Automated reconciliation | 11.0 s | 2.0 s |

### Additional functional tests

| Test scenario | Result |
|---|---|
| Empty exception report with preserved schema | PASS |
| Six simultaneous exceptions | PASS |
| Multiple violations on the same sales line | PASS |
| Duplicate note preservation | PASS |
| Sales report with 16 columns | PASS |
| Four reconciliation metrics | PASS |
| Detection of EUR 0.01 discrepancy | PASS |
