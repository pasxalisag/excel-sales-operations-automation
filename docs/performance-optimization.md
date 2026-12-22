# Power Query Performance Optimization

## Objective

Redesign the existing Power Query architecture to reduce
refresh times while preserving business rules, data quality
controls and reporting accuracy.

## Architecture comparison

| Component | V1 | V2 checkpoint |
|---|---|---|
| Power Queries | 50 | 13 |
| Quality rules | 14 | 14 |
| Validation approach | Independent QA queries | 3 validation functions |
| Configuration | Distributed | Centralized |
| Quality registry | Executable functions | Metadata-driven |
| Quality gate | Multiple dependencies | Reusable function |

## Benchmark environment

- Intel Core i7-6700HQ
- 16 GB RAM
- SSD storage
- Excel for Windows
- 24 sales lines
- 12 orders
- 8 customers
- 5 products
- 1 manual note

## Incremental performance measurements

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

## Quality gate comparison

| Version | First refresh | Second refresh |
|---|---:|---:|
| V1 | 206.0 s | 20.0 s |
| V2 | 10.0 s | 1.5 s |
| Observed reduction | 95.1% | 92.5% |

## Functional validation

| Test scenario | Expected | Result |
|---|---|---|
| Clean dataset | READY | PASS |
| Invalid quantities | BLOCKED | PASS |
| Inactive products | READY | PASS |
| Inactive product warnings | 24 | PASS |
| Duplicate notes | 2 warnings | PASS |
| Missing note ID | 1 warning | PASS |
| Unmatched note ID | 1 warning | PASS |

## Limitations

Measurements were collected manually on a small synthetic
dataset. First refresh refers to refresh after reopening
Excel. Second refresh refers to the subsequent execution.

Intermediate benchmarks produce different output shapes.
The quality gate comparison covers individual query refreshes,
not complete workbook refresh times.

These are preliminary observations. Repeated measurements,
larger datasets and full reporting regression tests are
required before drawing scalability conclusions.

## Next milestones

- Exception reporting
- Automated reconciliation
- Consolidated reporting output
- Performance tests with 1,000, 10,000 and 100,000 rows
- Functional regression testing
- Dashboard integration

## Second development checkpoint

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

### Remaining validation

- Integrated reporting performance
- Large dataset scalability
- Full regression testing
- Dashboard integration

## Integrated Processing and Scalability Testing

The V2 architecture consolidates sales reporting, data quality,
exception reporting, reconciliation and sales readiness into
a single Power Query output.

### Architecture

| Metric | V1 | V2 |
|---|---:|---:|
| Power Queries | 50 | 18 |
| Quality checks | 14 | 14 |
| Sales report columns | 10 | 16 |
| Power Query reporting outputs | 5 | 1 |

### Full Refresh All benchmarks

| Sales lines | First | Second | Third | Average |
|---|---:|---:|---:|---:|
| 24 | 9.5 s | 2.0 s | 2.5 s | 4.7 s |
| 1,000 | 10 s | 3 s | 5 s | 6 s |
| 10,000 | 25 s | 21 s | 29 s | 25 s |
| 100,000 | 220 s | 218 s | 217 s | 218.3 s |

### Financial validation at 100,000 lines

| Metric | Verified result |
|---|---:|
| Order lines | 100,000 |
| Orders | 50,000 |
| Units | 650,047 |
| Net sales EUR | 12,274,319.80 |
| Quality checks passed | 14/14 |
| Reconciliation checks passed | 4/4 |
| Exceptions | 0 |
| Sales status | READY |

### Reproducibility

Run the following command from the repository root:

    python scripts/generate_benchmarks.py

The generator creates isolated benchmark directories,
deterministic synthetic transactions and independently
calculated financial control totals.

The original input files remain unchanged.

### Performance assessment

The initial baseline refresh decreased from approximately
240 seconds in V1 to 9.5 seconds in V2.

The integrated V2 pipeline processed 10,000 sales lines
in 25 seconds on average and successfully reconciled
100,000 sales lines.

The 100,000-line benchmark exceeded the initial target
of 120 seconds. Further optimization remains possible.

These results describe the tested hardware, synthetic
data and current workbook configuration before final
dashboard integration.
