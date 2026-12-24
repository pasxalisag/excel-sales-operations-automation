// One row per flagged input row. Supply the output of a validation query.
(
    InputTable as table,
    CheckName as text,
    Severity as text,
    FieldName as text,
    DataSource as text
) as table =>
let
    OutputType = type table [
        Severity = text,
        QualityCheck = text,
        DataSource = text,
        SourceFile = nullable text,
        LineID = nullable text,
        OrderID = nullable text,
        Field = nullable text,
        InvalidValue = nullable text,
        Note = nullable text,
        Occurrences = nullable number
    ],

    Records = Table.ToRecords(InputTable),

    Exceptions =
        List.Transform(
            Records,
            (r as record) =>
                let
                    GetText = (ColumnName as text) as nullable text =>
                        try Text.From(
                            Record.FieldOrDefault(r, ColumnName, null),
                            "el-GR"
                        )
                        otherwise "[ERROR]",

                    ExceptionField =
                        if FieldName = "MissingFields"
                        then GetText("MissingFields")
                        else FieldName,

                    ExceptionValue =
                        if FieldName = "MissingFields"
                        then null
                        else GetText(FieldName),

                    NoteValue =
                        if Record.HasFields(r, "Notes")
                        then GetText("Notes")
                        else GetText("Note")
                in
                    {
                        Severity,
                        CheckName,
                        DataSource,
                        GetText("Source.Name"),
                        GetText("LineID"),
                        GetText("OrderID"),
                        ExceptionField,
                        ExceptionValue,
                        NoteValue,
                        Record.FieldOrDefault(r, "Occurrences", null)
                    }
        ),

    Result = Table.FromRows(Exceptions, OutputType)
in
    Result
