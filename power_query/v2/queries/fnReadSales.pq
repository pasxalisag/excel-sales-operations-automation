(Settings as record) as table =>
let
    RequiredColumns = {
        "LineID",
        "OrderID",
        "OrderDate",
        "CustomerID",
        "ProductID",
        "Quantity",
        "UnitNetCents"
    },

    Source = Settings[SalesFiles],

    Files = Table.SelectRows(
        Source,
        each
            [Extension] = Settings[FileExtension]
            and Text.StartsWith(
                [Name],
                Settings[FilePrefix]
            )
            and [Attributes]?[Hidden]? <> true
    ),

    ReadFile = (Content as binary, FileName as text) as table =>
        let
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

            WithSource = Table.AddColumn(
                Selected,
                "Source.Name",
                each FileName,
                type text
            )
        in
            WithSource,

    Imported = List.Transform(
        Table.ToRecords(Files),
        each ReadFile([Content], [Name])
    ),

    Combined = Table.Combine(
        Imported,
        RequiredColumns & {"Source.Name"}
    )
in
    Combined
