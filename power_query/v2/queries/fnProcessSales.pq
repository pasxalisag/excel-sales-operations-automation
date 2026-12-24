(Settings as record, Rules as table) as record =>

let
    // Import sales

    Sales = fnReadSales(Settings),

    // Import customers

    Customers = fnReadMaster(
        Settings,
        "Customers.txt",
        {
            "CustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "CustomerStatus"
        },
        "CustomerID"
    ),

    // Import products

    Products = fnReadMaster(
        Settings,
        "Products.txt",
        {
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        },
        "ProductID"
    ),

    // Enrich sales

    Enriched = fnEnrichSales(
        Sales,
        Customers,
        Products
    ),

    // Validate data

    SalesValidated = fnValidateSales(Enriched),

    MastersValidated = fnValidateMasters(
        SalesValidated
    ),

    ValidatedNotes = fnValidateNotes(
        Settings[Notes],
        Sales
    ),

    // Calculate quality results

    QualitySummary = fnQualitySummary(
        MastersValidated,
        ValidatedNotes,
        Rules
    ),

    SalesReady = fnQualityGate(
        QualitySummary,
        Table.RowCount(Sales)
    ),

    // Generate exceptions

    Exceptions = fnExceptionReport(
        MastersValidated,
        ValidatedNotes,
        Rules
    ),

    // Attach valid notes

    ValidNotes = Table.SelectRows(
        ValidatedNotes,
        each [NoteIssueCount] = 0
    ),

    NotesJoined = Table.NestedJoin(
        MastersValidated,
        {"LineID"},
        ValidNotes,
        {"LineID"},
        "NotesData",
        JoinKind.LeftOuter
    ),

    Final = Table.ExpandTableColumn(
        NotesJoined,
        "NotesData",
        {"Note"},
        {"Note"}
    ),

    // Prepare sales report

    SalesReport = fnPrepareReport(
        Final,
        SalesReady
    ),

    // Reconcile financial metrics

    Reconciliation = fnReconcile(
        Sales,
        SalesReport,
        SalesReady
    ),

    // Return processing results

    Output = [
        Sales = SalesReport,
        Quality = QualitySummary,
        Exceptions = Exceptions,
        Reconciliation = Reconciliation,
        SalesStatus =
            if SalesReady
            then "READY"
            else "BLOCKED"
    ]
in
    Output
