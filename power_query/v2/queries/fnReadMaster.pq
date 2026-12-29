(
    Settings as record,
    FileName as text,
    RequiredColumns as list,
    KeyColumn as text
) as table =>

let
    Files = Settings[MasterFiles],

    SelectedFile = Table.SelectRows(
        Files,
        each [Name] = FileName
    ),

    Content =
        if Table.RowCount(SelectedFile) = 1 then
            SelectedFile{0}[Content]
        else
            error Error.Record(
                "MasterFile",
                "Expected exactly one master file.",
                FileName
            ),

    Raw = Csv.Document(
        Content,
        [
            Delimiter = Settings[Delimiter],
            Encoding = Settings[Encoding],
            QuoteStyle = QuoteStyle.Csv
        ]
    ),

    Headers = Table.PromoteHeaders(
        Raw,
        [PromoteAllScalars = true]
    ),

    Selected = Table.SelectColumns(
        Headers,
        RequiredColumns
    ),

    Clean = Table.TransformColumns(
        Selected,
        List.Transform(
            RequiredColumns,
            each {_, Text.Trim, type nullable text}
        )
    ),

    Keys = List.Buffer(
        Table.Column(Clean, KeyColumn)
    ),

    Result =
        if List.IsEmpty(Keys) then
            error Error.Record(
                "EmptyMaster",
                "Master file is empty.",
                FileName
            )
        else if List.Contains(Keys, null)
            or List.Contains(Keys, "") then
            error Error.Record(
                "MissingKey",
                "Blank master key detected.",
                KeyColumn
            )
        else if List.Count(Keys)
            <> List.Count(List.Distinct(Keys)) then
            error Error.Record(
                "DuplicateKey",
                "Duplicate master key detected.",
                KeyColumn
            )
        else
            Clean
in
    Result
