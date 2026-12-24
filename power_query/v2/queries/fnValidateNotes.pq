(Notes as table, Sales as table) as table =>
let
    Typed = Table.TransformColumnTypes(
        Notes,
        {
            {"LineID", type text},
            {"Note", type text}
        }
    ),

    Clean = Table.TransformColumns(
        Typed,
        {
            {"LineID", Text.Trim, type nullable text},
            {"Note", Text.Trim, type nullable text}
        }
    ),

    NonEmpty = Table.SelectRows(
        Clean,
        each not (
            fnIsMissing([LineID])
            and fnIsMissing([Note])
        )
    ),

    Grouped = Table.Group(
        NonEmpty,
        {"LineID"},
        {
            {"Occurrences", each Table.RowCount(_), Int64.Type},
            {"Notes", each [Note], type list}
        }
    ),

    SalesKeys = Table.SelectColumns(
        Sales,
        {"LineID"}
    ),

    Joined = Table.NestedJoin(
        Grouped,
        {"LineID"},
        SalesKeys,
        {"LineID"},
        "SalesMatch",
        JoinKind.LeftOuter
    ),

    Validation = Table.AddColumn(
        Joined,
        "NoteIssues",
        each
            let
                MissingID = fnIsMissing([LineID]),

                Issues = List.RemoveNulls({

                    if MissingID then
                        "Missing Note Line IDs"
                    else null,

                    if not MissingID
                        and [Occurrences] > 1 then
                        "Duplicate Note Line IDs"
                    else null,

                    if not MissingID
                        and Table.IsEmpty([SalesMatch]) then
                        "Unmatched Note Line IDs"
                    else null
                })
            in
                Issues,
        type list
    ),

    RemoveHelper = Table.RemoveColumns(
        Validation,
        {"SalesMatch"}
    ),

    Expanded = Table.ExpandListColumn(
        RemoveHelper,
        "Notes"
    ),

    Renamed = Table.RenameColumns(
        Expanded,
        {{"Notes", "Note"}}
    ),

    IssueCount = Table.AddColumn(
        Renamed,
        "NoteIssueCount",
        each List.Count([NoteIssues]),
        Int64.Type
    )
in
    IssueCount
