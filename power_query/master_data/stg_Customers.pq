let
    Customers = fnReadMaster(
        "Customers.txt",
        {"CustomerID", "CustomerName", "Region", "SalesChannel", "CustomerStatus"},
        "CustomerID"
    )
in
    Customers
