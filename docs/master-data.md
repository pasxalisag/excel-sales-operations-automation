# V1 customer and product master data

The workbook reads [Customers.txt](../data/master/Customers.txt) and [Products.txt](../data/master/Products.txt) from the sibling of the sales folder configured in Config!B3. Both exports are fictional, UTF-8 and tab-separated. Keep IDs as text and preserve the original headers.

## From import to publication

[fnReadMaster](../power_query/master_data/fnReadMaster.pq) trims values and rejects empty masters, missing columns, blank keys and duplicate keys. [stg_Customers](../power_query/master_data/stg_Customers.pq) and [stg_Products](../power_query/master_data/stg_Products.pq) prepare eight customers and five products. Seven customers appear in January and February. C-006 is inactive and unused.

In the [workbook source](../power_query/Section1.m), stg_SalesWithMasters uses left joins so missing references remain visible for investigation. The five checks below are part of the 14-rule registry. The separate [preview](../power_query/master_data/test_SalesWithMasters.pq) is diagnostic. Its MasterCheck label does not determine the publication decision.

| Rule | Severity | Operator action |
|---|---|---|
| Missing Customer Reference | CRITICAL | Check the nonblank CustomerID against the customer export. |
| Missing Product Reference | CRITICAL | Check the nonblank ProductID against the product export. |
| Inactive Customer | WARNING | Review the customer status with the account owner. |
| Inactive Product | WARNING | Confirm the product may still be sold. |
| Invalid Standard Price | WARNING | Correct the matched product's price to positive whole cents. |

The separate Missing Required IDs rule catches blank sales IDs. Critical failures block the sales output. Warnings are reported without suppressing valid sales. Net revenue uses Quantity multiplied by UnitNetCents. Standard prices have no effect on revenue.

## Verify in a disposable copy

1. Confirm SO-202501-004-02 links C-002 to P-005. Nine units at 3,575 cents give €321.75.
2. Remove C-002 from the customer export. The baseline should flag two missing references and block publication. Restore the row and refresh.
3. Set P-005 to INACTIVE. Expect five product warnings on the two-month sample. Restore ACTIVE and refresh.
4. Duplicate P-005 in Products.txt. Expect a DuplicateKey import error. Discard stale results, restore the original file and refresh again.
5. Check READY, zero exceptions and all four matched totals against the [baseline](v1-guide.md).
