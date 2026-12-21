# Customer and product master data

Use a preview query to check each sales line against two fictional ERP exports. The existing workbook reports stay unchanged. Applying the patch adds text files to the repository. Excel needs a one-time manual import of the Power Query code.

## Import into Excel for Windows

1. Open a copy of the current workbook. Check that the named cell `SalesFolderPath` points to the local `data\sales` folder. Its sibling `data\master` must contain [Customers.txt](../data/master/Customers.txt) and [Products.txt](../data/master/Products.txt). Both files use UTF-8 and tab separators. Keep the March export in `data\refresh_test`.
2. Open **Data → Get Data → From Other Sources → Blank Query**. For each file in the table, create a separate query and use the exact query name. Paste the entire file into **Home → Advanced Editor**. Use **Only Create Connection** for these new queries.
3. Check the last query in Power Query Editor. Leave the existing `rpt_Sales`, `stg_Sales`, controls and notes unchanged.

| Query | M source | Group | Expected result |
|---|---|---|---|
| fnReadMaster | [Function](../power_query/master_data/fnReadMaster.pq) | 03 - Functions | Three parameters. No manual invocation needed. |
| stg_Customers | [Customer master](../power_query/master_data/stg_Customers.pq) | 02 - Staging | 8 unique customers |
| stg_Products | [Product master](../power_query/master_data/stg_Products.pq) | 02 - Staging | 5 unique products |
| test_SalesWithMasters | [Preview](../power_query/master_data/test_SalesWithMasters.pq) | 05 - Testing | 24 rows with MasterCheck = PASS |

The function trims surrounding whitespace. Master IDs must be present, unique and case-sensitive. Missing required columns, duplicate keys and empty masters interrupt the preview. Left joins retain unknown sales keys for review. A blank name or unmatched key raises CHECK CUSTOMER or CHECK PRODUCT. Status must equal ACTIVE. A malformed price yields an error in the price cell and CHECK STANDARD PRICE. This preview does not feed the publication controls or the nine production checks.

## Test the join

| Sales input | Unique lines | Orders | Units | Net sales in EUR | MasterCheck |
|---|---:|---:|---:|---:|---|
| January and February | 24 | 12 | 165 | 3,059.50 | 24 PASS |
| January through March | 36 | 18 | 251 | 4,901.25 | 36 PASS |

- Spot-check line `SO-202501-004-02`. Customer `C-002` should read North Quay Distribution and product `P-005` should read Daily Multivitamin 120 tablets. The line has 9 units at 3,575 cents each.
- The eight possible customer codes come from the sample generator. Seven appear in sales. The unused customer `C-006` is intentionally inactive. An unused master record should never add a sales row.
- Names, regions, channels, brands and statuses are illustrative. The five positive `StandardPriceCents` amounts use the sample generator's prices as a synthetic baseline. Actual net revenue always uses `Quantity * UnitNetCents`. Real standard prices need an independent price list and effective dates. This preview does not enforce a discount policy.
- For negative tests, work on copies. Temporarily remove customer C-002 and check that all original lines survive with the affected lines flagged. Restore the record. Then duplicate P-005 in Products.txt and expect a DuplicateKey error. Restore the original copy before refreshing again.
