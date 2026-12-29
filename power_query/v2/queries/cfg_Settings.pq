let
    Source =
        Excel.CurrentWorkbook()
        {[Name="SalesFolderPath"]}[Content],

    SalesFolder =
        Text.TrimEnd(
            Text.Trim(Table.FirstValue(Source)),
            {"\"}
        ),

    DataFolder =
        Text.BeforeDelimiter(
            SalesFolder,
            "\",
            {0, RelativePosition.FromEnd}
        ),

    Settings = [
        SalesFolder = SalesFolder,
        SalesFiles = Folder.Contents(SalesFolder),
        MasterFolder = DataFolder & "\master",
        MasterFiles = Folder.Contents(DataFolder & "\master"),
        FilePrefix = "Sales_",
        FileExtension = ".txt",
        Delimiter = "#(tab)",
        Encoding = 65001,
        Culture = "el-GR",

        Notes = Excel.CurrentWorkbook()
            {[Name="Notes"]}[Content]
    ]
in
    Settings
