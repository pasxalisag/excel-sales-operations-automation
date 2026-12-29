(
    Sales as table,
    Report as table,
    SalesReady as logical
) as table =>

let
    // Prepare source data

    SourceData = Table.TransformColumnTypes(
        Table.SelectColumns(
            Sales,
            {"OrderID", "Quantity", "UnitNetCents"}
        ),
        {
            {"Quantity", Int64.Type},
            {"UnitNetCents", Int64.Type}
        },
        "en-US"
    ),

    // Calculate source totals

    SourceTotals = [
        OrderLines = Table.RowCount(SourceData),

        Orders = List.Count(
            List.Distinct(SourceData[OrderID])
        ),

        Units = List.Sum(SourceData[Quantity]),

        NetSalesEUR = List.Sum(
            List.Transform(
                Table.ToRecords(SourceData),
                each [Quantity] * [UnitNetCents]
            ),
            Precision.Decimal
        ) / 100
    ],

    // Calculate report totals

    ReportTotals = [
        OrderLines = Table.RowCount(Report),

        Orders = List.Count(
            List.Distinct(Report[OrderID])
        ),

        Units = List.Sum(Report[Quantity]),

        NetSalesEUR = List.Sum(
            Report[NetSalesEUR],
            Precision.Decimal
        )
    ],

    // Compare individual metrics

    CompareMetric =
        (Metric as text, Field as text) as list =>
        let
            SourceValue =
                if SalesReady then
                    try Record.Field(SourceTotals, Field)
                    otherwise null
                else null,

            ReportValue =
                if SalesReady then
                    try Record.Field(ReportTotals, Field)
                    otherwise null
                else null,

            Difference =
                if SourceValue = null
                    or ReportValue = null
                then null
                else Number.Round(
                    ReportValue - SourceValue,
                    4
                ),

            Status =
                if not SalesReady then "BLOCKED"
                else if Difference = null then "ERROR"
                else if Difference = 0 then "PASS"
                else "FAIL"
        in
            {
                Metric,
                SourceValue,
                ReportValue,
                Difference,
                Status
            },

    // Build reconciliation report

    Result = #table(
        type table [
            Metric = text,
            SourceValue = nullable number,
            ReportValue = nullable number,
            Difference = nullable number,
            Status = text
        ],
        {
            CompareMetric("Order Lines", "OrderLines"),
            CompareMetric("Total Orders", "Orders"),
            CompareMetric("Total Units", "Units"),
            CompareMetric("Net Sales EUR", "NetSalesEUR")
        }
    )
in
    Result
