(Sales as table) as table =>
let
    // Count occurrences of each LineID

    Counts = Table.Group(
        Sales,
        {"LineID"},
        {
            {"Occurrences", each Table.RowCount(_), Int64.Type}
        }
    ),

    Joined = Table.NestedJoin(
        Sales,
        {"LineID"},
        Counts,
        {"LineID"},
        "Counts",
        JoinKind.LeftOuter
    ),

    Expanded = Table.ExpandTableColumn(
        Joined,
        "Counts",
        {"Occurrences"}
    ),

    // Identify missing required fields

    MissingFields = Table.AddColumn(
        Expanded,
        "MissingFields",
        each Text.Combine(
            List.RemoveNulls({
                if fnIsMissing([OrderID])
                    then "OrderID" else null,

                if fnIsMissing([CustomerID])
                    then "CustomerID" else null,

                if fnIsMissing([ProductID])
                    then "ProductID" else null
            }),
            ", "
        ),
        type text
    ),

    // Evaluate sales quality rules

    Validation = Table.AddColumn(
        MissingFields,
        "SalesIssues",
        each
            let
                RawDate = [OrderDate],

                DateFormat = [
                    Format = "yyyy-MM-dd",
                    Culture = "en-US"
                ],

                ParsedDate =
                    try Date.FromText(
                        RawDate,
                        DateFormat
                    )
                    otherwise null,

                InvalidDate =
                    ParsedDate = null
                    or Date.ToText(
                        ParsedDate,
                        DateFormat
                    ) <> RawDate,

                Issues = List.RemoveNulls({

                    if [Occurrences] > 1 then
                        "Duplicate Line IDs"
                    else null,

                    if fnIsMissing([LineID]) then
                        "Missing Line IDs"
                    else null,

                    if [MissingFields] <> "" then
                        "Missing Required IDs"
                    else null,

                    if not fnIsPositiveInteger([Quantity]) then
                        "Invalid Quantity"
                    else null,

                    if not fnIsPositiveInteger([UnitNetCents]) then
                        "Invalid Unit Price"
                    else null,

                    if InvalidDate then
                        "Invalid Order Date"
                    else null
                })
            in
                Issues,
        type list
    ),

    IssueCount = Table.AddColumn(
        Validation,
        "SalesIssueCount",
        each List.Count([SalesIssues]),
        Int64.Type
    )

in
    IssueCount
