// Use the existing single-cell SalesFolderPath. Only the two sibling master files are allowed.
(fileName as text, columns as list, key as text) as table =>
let
    Config = Excel.CurrentWorkbook(){[Name = "SalesFolderPath"]}[Content],
    Folder = Text.Trim(Text.From(Table.FirstValue(Config))),
    Normalized = Text.TrimEnd(Text.Replace(Folder, "/", "\"), {"\"}),
    Parent = Text.BeforeDelimiter(Normalized, "\", {0, RelativePosition.FromEnd}),
    Path =
        if not List.Contains({"Customers.txt", "Products.txt"}, fileName) then
            error Error.Record("MasterFile", "Unexpected master file.", fileName)
        else if not Text.EndsWith(Normalized, "\sales", Comparer.OrdinalIgnoreCase) then
            error Error.Record("MasterPath", "SalesFolderPath must end in the sales folder.", Folder)
        else
            Parent & "\master\" & fileName,
    Raw = Csv.Document(File.Contents(Path), [
        Delimiter = "#(tab)", Encoding = 65001, QuoteStyle = QuoteStyle.Csv
    ]),
    Headers = Table.PromoteHeaders(Raw, [PromoteAllScalars = true]),
    Selected = Table.SelectColumns(Headers, columns),
    Clean = Table.TransformColumns(Selected,
        List.Transform(columns, (c) => {c, Text.Trim, type nullable text})),
    Keys = Table.Column(Clean, key),
    Result =
        if List.IsEmpty(Keys) then
            error Error.Record("EmptyMaster", "The master has no records.", fileName)
        else if List.Contains(Keys, null) or List.Contains(Keys, "") then
            error Error.Record("MissingKey", "Found a blank master key.", key)
        else if List.Count(List.Distinct(Keys)) <> List.Count(Keys) then
            error Error.Record("DuplicateKey", "Master keys must be unique after trimming.", key)
        else Clean
in
    Result
