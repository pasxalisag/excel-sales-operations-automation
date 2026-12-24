(
    Sales as table,
    Customers as table,
    Products as table
) as table =>

let
    CustomersJoined = Table.NestedJoin(
        Sales,
        {"CustomerID"},
        Customers,
        {"CustomerID"},
        "Customer",
        JoinKind.LeftOuter
    ),

    CustomerDetails = Table.ExpandTableColumn(
        CustomersJoined,
        "Customer",
        {
            "CustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "CustomerStatus"
        },
        {
            "MatchedCustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "CustomerStatus"
        }
    ),

    ProductsJoined = Table.NestedJoin(
        CustomerDetails,
        {"ProductID"},
        Products,
        {"ProductID"},
        "Product",
        JoinKind.LeftOuter
    ),

    ProductDetails = Table.ExpandTableColumn(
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
    )
in
    ProductDetails
