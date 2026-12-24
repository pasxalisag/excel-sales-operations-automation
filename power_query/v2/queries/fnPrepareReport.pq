(
    Sales as table,
    SalesReady as logical
) as table =>

let
    // Apply quality gate

    Validated =
        if SalesReady then
            Sales
        else
            Table.FirstN(Sales, 0),

    // Apply data types

    Typed = Table.TransformColumnTypes(
        Validated,
        {
            {"LineID", type text},
            {"OrderID", type text},
            {"OrderDate", type date},
            {"CustomerID", type text},
            {"ProductID", type text},
            {"Quantity", Int64.Type},
            {"UnitNetCents", Int64.Type}
        },
        "en-US"
    ),

    // Calculate unit price

    UnitPrice = Table.AddColumn(
        Typed,
        "UnitNetEUR",
        each [UnitNetCents] / 100,
        Currency.Type
    ),

    // Calculate net sales

    Revenue = Table.AddColumn(
        UnitPrice,
        "NetSalesEUR",
        each [Quantity] * [UnitNetCents] / 100,
        Currency.Type
    ),

    // Select reporting columns

    Result = Table.SelectColumns(
        Revenue,
        {
            "LineID",
            "OrderID",
            "OrderDate",
            "CustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "Quantity",
            "UnitNetEUR",
            "NetSalesEUR",
            "Note",
            "Source.Name"
        }
    )
in
    Result
