# Requirements for the first release

The sales coordinator receives one UTF-8 tab-delimited text file per month. Each file contains order lines for that month. The coordinator needs to refresh sales without copying rows and keep a note on a specific product line, even when the order has several products.

## Data contract

| Field | Type | Meaning |
|---|---|---|
| LineID | Text | Unique and stable across all exports. Key for manual notes. |
| OrderID | Text | One order may contain several lines. |
| OrderDate | Date | ISO year-month-day. |
| CustomerID | Text | Customer code. |
| ProductID | Text | Product code. |
| Quantity | Whole number | Positive units sold. |
| UnitNetCents | Whole number | Net unit price in euro cents after discounts and before VAT. |

Calculate net sales in euros as quantity multiplied by unit net cents, divided by 100. Keep the source filename for each line. Reject blank or duplicate line IDs before calculating totals. Report the offending IDs and filenames so the source can be corrected.

## Manual notes

Create a separate editable Excel table named `Notes` with columns `LineID` and `Note`. Enter one note per line. Flag duplicate note keys and unmatched notes. Preserve every sales line when merging the notes by LineID. Never write notes directly into a query result.

| LineID | Note |
|---|---|
| SO-202501-004-02 | Confirm delivery date |

## Acceptance tests

1. **Baseline.** Confirm the January and February controls in the README. Only product P-005 on order SO-202501-004 should show the note. Product P-001 on the same order should remain blank.
2. **Reorder.** Sort the source rows by LineID in a test copy, keeping the header first. Refresh. Verify both product lines and the totals.
3. **New month.** Copy the March export from `data/refresh_test` into `data/sales`. Refresh twice. Both runs must match the January through March controls. The note must appear exactly once.
4. **Duplicate import.** In a test copy, add a second copy of January under a new filename. Expect 12 conflicting line IDs and a visible warning. Do not publish inflated totals. Remove the extra file and refresh to restore the prior controls.

Pricing rules, larger datasets and management reporting follow after these checks pass.
