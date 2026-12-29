let
    // Execute central processing

    Result = fnProcessSales(
        cfg_Settings,
        cfg_QualityRules
    ),

    // Identify report types

    AddReportType =
        (InputTable as table, ReportName as text) as table =>
            Table.AddColumn(
                InputTable,
                "ReportType",
                each ReportName,
                type text
            ),

    // Prepare individual outputs

    Sales = AddReportType(
        Result[Sales],
        "SALES"
    ),

    Quality = AddReportType(
        Result[Quality],
        "QUALITY"
    ),

    Exceptions = AddReportType(
        Result[Exceptions],
        "EXCEPTIONS"
    ),

    Reconciliation = AddReportType(
        Result[Reconciliation],
        "RECONCILIATION"
    ),

    Status = #table(
        type table [
            ReportType = text,
            SalesStatus = text
        ],
        {
            {"STATUS", Result[SalesStatus]}
        }
    ),

    // Combine all outputs

    Combined = Table.Combine({
        Sales,
        Quality,
        Exceptions,
        Reconciliation,
        Status
    }),

    // Move report identifier to first column

    Output = Table.ReorderColumns(
        Combined,
        {"ReportType"} &
        List.RemoveItems(
            Table.ColumnNames(Combined),
            {"ReportType"}
        )
    )
in
    Output
