# Excel Sales Operations & Reporting Automation

A supplement distributor wants to consolidate monthly ERP exports without losing the notes its sales team records on individual order lines. This repository starts with the requirements and synthetic test inputs for that workflow. The Excel implementation is the next milestone.

## First milestone

1. Create a blank workbook named `Sales_Operations.xlsx` alongside this README. Keep it outside the data folder.
2. In Power Query, connect to the **data/sales** folder only. Select the two sales text files. Combine them using Tab as the delimiter, UTF-8 encoding and the first row of each file as the header.
3. Apply the types in [Requirements](docs/requirements.md). Keep the source filename. Load the combined query as a table named `Sales`.
4. Check the baseline below before introducing any new files. Then follow the manual notes and refresh tests in the requirements.

| Input | Order lines | Orders | Units | Net sales (EUR) |
|---|---:|---:|---:|---:|
| January and February | 24 | 12 | 165 | 3,059.50 |
| January through March | 36 | 18 | 251 | 4,901.25 |

March is reserved for the refresh test. Use a copy of the workbook and data for testing. All amounts exclude VAT.

## Reproduce the sample

The text files are ready to import. No Python installation is needed for Excel. To regenerate missing originals, run `python scripts/sample.py` from the project root using Python 3.9 or later. Run `python scripts/check.py` to verify the sample data independently of Excel. The checks do not run Power Query.

All records are fictional. No company or client files are included.
