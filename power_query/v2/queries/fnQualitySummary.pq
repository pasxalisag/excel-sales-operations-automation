(
    Sales as table,
    Notes as table,
    Rules as table
) as table =>

let
    // Population counts

    SalesCount = Table.RowCount(Sales),
    NotesCount = Table.RowCount(Notes),

    // Collect existing validation results

    AllIssues = List.Buffer(
        List.Combine({
            List.Combine(Sales[SalesIssues]),
            List.Combine(Sales[MasterIssues]),
            List.Combine(Notes[NoteIssues])
        })
    ),

    // Detect unregistered issues

    UnknownIssues = List.Difference(
        List.Distinct(AllIssues),
        Rules[QualityCheck]
    ),

    ValidatedRules =
        if not List.IsEmpty(UnknownIssues) then
            error Error.Record(
                "UnknownRule",
                "Unregistered quality checks detected.",
                UnknownIssues
            )
        else
            Rules,

    // Count affected rows

    AddAffectedRows = Table.AddColumn(
        ValidatedRules,
        "AffectedRows",
        each
            let
                Rule = [QualityCheck]
            in
                List.Count(
                    List.Select(
                        AllIssues,
                        each _ = Rule
                    )
                ),
        Int64.Type
    ),

    // Determine population size

    AddTotalRows = Table.AddColumn(
        AddAffectedRows,
        "TotalRows",
        each
            if [DataSource] = "Notes"
            then NotesCount
            else SalesCount,
        Int64.Type
    ),

    // Evaluate quality status

    AddStatus = Table.AddColumn(
        AddTotalRows,
        "Status",
        each
            if [TotalRows] = 0 then "NO DATA"
            else if [AffectedRows] = 0 then "PASS"
            else "FAIL",
        type text
    )
in
    AddStatus
