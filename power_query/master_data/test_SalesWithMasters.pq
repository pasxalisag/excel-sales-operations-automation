let
    // Merge Customer Master

    CustomersJoined = Table.NestedJoin(
        stg_Sales,
        {"CustomerID"},
        stg_Customers,
        {"CustomerID"},
        "Customer",
        JoinKind.LeftOuter
    ),

    CustomerDetails = Table.ExpandTableColumn(
        CustomersJoined,
        "Customer",
        {"CustomerName", "Region", "SalesChannel", "CustomerStatus"}
    ),

    // Merge Product Master

    ProductsJoined = Table.NestedJoin(
        CustomerDetails,
        {"ProductID"},
        stg_Products,
        {"ProductID"},
        "Product",
        JoinKind.LeftOuter
    ),

    Details = Table.ExpandTableColumn(
        ProductsJoined,
        "Product",
        {
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        },
        {
            "MatchedProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        }
    ),

    // Master Data Validation

    Validation = Table.AddColumn(
        Details,
        "MasterCheck",
        each
            let
                HasProduct = [MatchedProductID] <> null,

                Price =
                    try [StandardPriceCents]
                    otherwise null,

                Issues = List.RemoveNulls({

                    // Customer Validation

                    if [CustomerName] = null
                        or [CustomerName] = ""
                    then "CHECK CUSTOMER"
                    else if [CustomerStatus] <> "ACTIVE"
                    then "CHECK CUSTOMER STATUS"
                    else null,

                    // Product Existence

                    if not HasProduct
                        or [ProductName] = null
                        or [ProductName] = ""
                    then "CHECK PRODUCT"
                    else null,

                    // Product Status

                    if HasProduct
                        and [ProductStatus] <> "ACTIVE"
                    then "CHECK PRODUCT STATUS"
                    else null,

                    // Standard Price Validation

                    if not HasProduct then null
                    else if Price = null or Price <= 0
                    then "CHECK STANDARD PRICE"
                    else null
                })
            in
                if List.IsEmpty(Issues)
                then "PASS"
                else Text.Combine(Issues, ", "),
        type text
    ),

    // Remove temporary matching field

    Check = Table.RemoveColumns(
        Validation,
        {"MatchedProductID"}
    )
in
    Check