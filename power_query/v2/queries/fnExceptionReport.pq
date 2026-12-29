(
    Sales as table,
    Notes as table,
    Rules as table
) as table =>

let
    // Combine sales and master issues

    SalesWithIssues = Table.AddColumn(
        Sales,
        "QualityCheck",
        each List.Combine({
            [SalesIssues],
            [MasterIssues]
        }),
        type list
    ),

    SalesExceptions = Table.ExpandListColumn(
        SalesWithIssues,
        "QualityCheck"
    ),

    // Expand note issues

    NotesWithIssues = Table.RenameColumns(
        Notes,
        {{"NoteIssues", "QualityCheck"}}
    ),

    NoteExceptions = Table.ExpandListColumn(
        NotesWithIssues,
        "QualityCheck"
    ),

    // Combine flagged records

    Combined = Table.SelectRows(
        Table.Combine({
            SalesExceptions,
            NoteExceptions
        }),
        each [QualityCheck] <> null
            and [QualityCheck] <> ""
    ),

    // Group exceptions by rule

    Grouped = Table.Group(
        Combined,
        {"QualityCheck"},
        {
            {"Rows", each _, type table}
        }
    ),

    // Build rule lookup

    RuleLookup = Record.FromList(
        Table.ToRecords(Rules),
        Rules[QualityCheck]
    ),

    // Format exceptions

    ExceptionTables = List.Transform(
        Table.ToRecords(Grouped),
        (Group as record) =>
            let
                Rule = Record.Field(
                    RuleLookup,
                    Group[QualityCheck]
                ),

                InputRows =
                    if Rule[QualityCheck]
                        = "Duplicate Note Line IDs"
                    then Group[Rows]
                    else Table.RemoveColumns(
                        Group[Rows],
                        {"Occurrences"},
                        MissingField.Ignore
                    )
            in
                fnBuildExceptions(
                    InputRows,
                    Rule[QualityCheck],
                    Rule[Severity],
                    Rule[FieldName],
                    Rule[DataSource]
                )
    ),

    // Preserve schema when no exceptions exist

    EmptyResult = fnBuildExceptions(
        #table({}, {}),
        "",
        "",
        "",
        ""
    ),

    Result = Table.Combine(
        {EmptyResult} & ExceptionTables
    ),

    Sorted = Table.Sort(
        Result,
        {
            {"Severity", Order.Ascending},
            {"QualityCheck", Order.Ascending},
            {"LineID", Order.Ascending}
        }
    )
in
    Sorted
