section Section1;

shared stg_Sales = let
    Source = raw_Sales,
    #"Set Data Types" = Table.TransformColumnTypes(Source,{{"LineID", type text}, {"OrderID", type text}, {"OrderDate", type date}, {"CustomerID", type text}, {"ProductID", type text}, {"Quantity", Int64.Type}, {"UnitNetCents", Int64.Type}})
in
    #"Set Data Types";

shared #"Sample File" = let
    Source = Folder.Files(
        Excel.CurrentWorkbook(){[Name="SalesFolderPath"]}[Content]{0}[Column1]
    ),

    #"Filter TXT Files" =
        Table.SelectRows(
            Source,
            each [Extension] = ".txt"
        ),

    #"Filter Sales Files" =
        Table.SelectRows(
            #"Filter TXT Files",
            each Text.StartsWith([Name], "Sales_")
        ),

    Navigation1 = #"Filter Sales Files"{0}[Content]
in
    Navigation1;

shared Parameter1 = #"Sample File" meta [IsParameterQuery=true, BinaryIdentifier=#"Sample File", Type="Binary", IsParameterQueryRequired=true];

shared #"Transform Sample File" = let
    Source = Csv.Document(Parameter1,[Delimiter="#(tab)", Columns=7, Encoding=65001, QuoteStyle=QuoteStyle.None]),
    #"Change Type" = Table.TransformColumnTypes(Source,{{"Column1", type text}, {"Column2", type text}, {"Column3", type text}, {"Column4", type text}, {"Column5", type text}, {"Column6", type text}, {"Column7", type text}}),
    #"Promoted Headers" = Table.PromoteHeaders(#"Change Type", [PromoteAllScalars=true])
in
    #"Promoted Headers";

[ FunctionQueryBinding = "{""exemplarFormulaName"":""Transform Sample File""}" ]
shared #"Transform File" = let
    Source = (Parameter1 as binary) => let
        Source = Csv.Document(Parameter1,[Delimiter="#(tab)", Columns=7, Encoding=65001, QuoteStyle=QuoteStyle.None]),
        #"Change Type" = Table.TransformColumnTypes(Source,{{"Column1", type text}, {"Column2", type text}, {"Column3", type text}, {"Column4", type text}, {"Column5", type text}, {"Column6", type text}, {"Column7", type text}}),
        #"Promoted Headers" = Table.PromoteHeaders(#"Change Type", [PromoteAllScalars=true])
    in
        #"Promoted Headers"
in
    Source;

shared qa_DuplicateLineIDs = let
    Source = stg_Sales,
    #"Identify Duplicate LineIDs" = let columnNames = {"LineID"}, addCount = Table.Group(Source, columnNames, {{"Count", Table.RowCount, type number}}), selectDuplicates = Table.SelectRows(addCount, each [Count] > 1), removeCount = Table.RemoveColumns(selectDuplicates, "Count") in Table.Join(Source, columnNames, removeCount, columnNames, JoinKind.Inner)
in
    #"Identify Duplicate LineIDs";

shared qa_MissingLineIDs = let
    Source = stg_Sales,
    #"Identify Missing LineIDs" = Table.SelectRows(Source, each fnIsMissing([LineID]))
in
    #"Identify Missing LineIDs";

shared test_MissingLineIDs = let
    Source = #table(
    {"LineID"},
    {
        {"SO-001"},
        {null},
        {""},
        {"   "},
        {"SO-002"}
    }
),
    #"Identify Missing LineIDs" = Table.SelectRows(Source, each fnIsMissing([LineID]))
in
    #"Identify Missing LineIDs";

shared fnIsMissing = let
    Source = (value as nullable text) as logical =>
    value = null or Text.Trim(value) = ""
in
    Source;

shared qa_MissingRequiredIDs = let
    Source = stg_Sales,

    #"Identify Missing Required IDs" =
        Table.SelectRows(Source, each
            fnIsMissing([OrderID]) or
            fnIsMissing([CustomerID]) or
            fnIsMissing([ProductID])
        ),

    #"Add Missing Fields Description" =
        Table.AddColumn(
            #"Identify Missing Required IDs",
            "MissingFields",
            each Text.Combine(
                {
                    if fnIsMissing([OrderID]) then "OrderID" else null,
                    if fnIsMissing([CustomerID]) then "CustomerID" else null,
                    if fnIsMissing([ProductID]) then "ProductID" else null
                },
                ", "
            ),
            type text
        )
in
    #"Add Missing Fields Description";

shared test_MissingRequiredIDs = let
    Source = #table(
    {"OrderID", "CustomerID", "ProductID"},
    {
        {"SO-001", "C-001", "P-001"},
        {"SO-002", null, "P-002"},
        {"SO-003", "", null},
        {null, "C-004", "P-004"},
        {null, null, null},
        {"SO-006", "   ", "P-006"}
    }
),

    #"Identify Missing Required IDs" =
        Table.SelectRows(Source, each
            fnIsMissing([OrderID]) or
            fnIsMissing([CustomerID]) or
            fnIsMissing([ProductID])
        ),

    #"Add Missing Fields Description" =
        Table.AddColumn(
            #"Identify Missing Required IDs",
            "MissingFields",
            each Text.Combine(
                {
                    if fnIsMissing([OrderID]) then "OrderID" else null,
                    if fnIsMissing([CustomerID]) then "CustomerID" else null,
                    if fnIsMissing([ProductID]) then "ProductID" else null
                },
                ", "
            ),
            type text
        )
in
    #"Add Missing Fields Description";

shared qa_InvalidQuantity = let
    Source = raw_Sales,

    #"Identify Invalid Quantity" =
        Table.SelectRows(
            Source,
            each not fnIsPositiveInteger([Quantity])
        )
in
    #"Identify Invalid Quantity";

shared raw_Sales = let
    Source = Folder.Files(
    Excel.CurrentWorkbook(){[Name="SalesFolderPath"]}[Content]{0}[Column1]
),
    #"Filter TXT Files" = Table.SelectRows(Source, each [Extension] = ".txt"),
    #"Filter Sales Files" = Table.SelectRows(#"Filter TXT Files", each Text.StartsWith([Name], "Sales_")),
    #"Filtered Hidden Files1" = Table.SelectRows(#"Filter Sales Files", each [Attributes]?[Hidden]? <> true),
    #"Invoke Custom Function1" = Table.AddColumn(#"Filtered Hidden Files1", "Transform File", each #"Transform File"([Content])),
    #"Renamed Columns1" = Table.RenameColumns(#"Invoke Custom Function1", {"Name", "Source.Name"}),
    #"Removed Other Columns1" = Table.SelectColumns(#"Renamed Columns1", {"Source.Name", "Transform File"}),
    #"Expanded Table Column1" = Table.ExpandTableColumn(#"Removed Other Columns1", "Transform File", {"LineID", "OrderID", "OrderDate", "CustomerID", "ProductID", "Quantity", "UnitNetCents"})
in
    #"Expanded Table Column1";

shared fnIsPositiveInteger = (value as any) as logical =>
let
    RawText = try Text.Trim(Text.From(value, "en-US"))
              otherwise null,

    IsValid =
        if RawText = null or RawText = "" then
            false
        else
            Text.Select(RawText, {"0".."9"}) = RawText
            and (try Int64.From(RawText, "en-US") > 0
                 otherwise false)
in
    IsValid;

shared test_fnIsPositiveInteger = let
    Source = #table(
        {"TestCase", "Input", "Expected"},
        {
            {"Positive Integer", 15, true},
            {"Integer as Text", "15", true},
            {"Zero", 0, false},
            {"Negative Integer", -5, false},
            {"Decimal Number", 2.7, false},
            {"Decimal Comma", "2,7", false},
            {"Decimal Point", "2.7", false},
            {"Invalid Text", "ABC", false},
            {"Null Value", null, false},
            {"Empty String", "", false},
            {"Whitespace", "   ", false},
            {"Trimmed Integer", " 15 ", true}
        }
    ),

    #"Calculate Actual" =
        Table.AddColumn(
            Source,
            "Actual",
            each try fnIsPositiveInteger([Input])
                 otherwise null,
            type nullable logical
        ),

    #"Evaluate Test Result" =
        Table.AddColumn(
            #"Calculate Actual",
            "Result",
            each if [Expected] = [Actual]
                 then "PASS"
                 else "FAIL",
            type text
        )
in
    #"Evaluate Test Result";

shared qa_InvalidUnitPrice = let
    Source = raw_Sales,

    #"Identify Invalid Unit Price" =
        Table.SelectRows(
            Source,
            each not fnIsPositiveInteger([UnitNetCents])
        )
in
    #"Identify Invalid Unit Price";

shared qa_InvalidOrderDate = let
    Source = raw_Sales,

    #"Identify Invalid Order Date" =
        Table.SelectRows(
            Source,
            each
                let
                    RawDate = [OrderDate],

                    ParsedDate =
                        try Date.FromText(
                            RawDate,
                            [Format = "yyyy-MM-dd", Culture = "en-US"]
                        )
                        otherwise null
                in
                    ParsedDate = null or
                    Date.ToText(
                        ParsedDate,
                        [Format = "yyyy-MM-dd", Culture = "en-US"]
                    ) <> RawDate
        )
in
    #"Identify Invalid Order Date";

shared rpt_DataQualitySummary = let
    Source = ctl_QualityResults,

    Result = Table.SelectColumns(
        Source,
        {
            "QualityCheck",
            "AffectedRows",
            "TotalRows",
            "Status"
        }
    )
in
    Result;

shared rpt_ControlTotals = let
    Source = Table.Buffer(Table.SelectColumns(stg_Sales, {"OrderID", "Quantity", "UnitNetCents"})),

    TotalLines = Table.RowCount(Source),

    TotalOrders = List.Count(
        List.Distinct(Source[OrderID])
    ),

    TotalUnits = List.Sum(Source[Quantity]),

    TotalRevenue = List.Sum(
        List.Transform(
            Table.ToRecords(Source),
            each [Quantity] * [UnitNetCents]
        )
    ) / 100,

    Summary = #table(
        {"OrderLines", "Orders", "Units", "NetSalesEUR"},
        {{TotalLines, TotalOrders, TotalUnits, TotalRevenue}}
    ),

    #"Set Data Types" = Table.TransformColumnTypes(
        Summary,
        {
            {"OrderLines", Int64.Type},
            {"Orders", Int64.Type},
            {"Units", Int64.Type},
            {"NetSalesEUR", Currency.Type}
        }
    )
in
    #"Set Data Types";

shared raw_Notes = let
    Source = Excel.CurrentWorkbook(){[Name="Notes"]}[Content]
in
    Source;

shared stg_Notes = let
    Source = raw_Notes,

    #"Set Data Types" =
        Table.TransformColumnTypes(
            Source,
            {
                {"LineID", type text},
                {"Note", type text}
            }
        ),

    #"Trim Text" =
        Table.TransformColumns(
            #"Set Data Types",
            {
                {"LineID", Text.Trim, type nullable text},
                {"Note", Text.Trim, type nullable text}
            }
        ),

    #"Remove Empty Rows" =
        Table.SelectRows(
            #"Trim Text",
            each not (
                fnIsMissing([LineID]) and
                fnIsMissing([Note])
            )
        )
in
    #"Remove Empty Rows";

shared qa_MissingNoteLineIDs = let
    Source = stg_Notes,

    #"Identify Missing Line IDs" =
        Table.SelectRows(
            Source,
            each fnIsMissing([LineID])
        )
in
    #"Identify Missing Line IDs";

shared qa_DuplicateNoteLineIDs = let
    Source = stg_Notes,

    #"Exclude Missing Line IDs" =
        Table.SelectRows(
            Source,
            each not fnIsMissing([LineID])
        ),

    #"Group by Line ID" =
        Table.Group(
            #"Exclude Missing Line IDs",
            {"LineID"},
            {
                {"Occurrences", each Table.RowCount(_), Int64.Type},
                {"Notes", each [Note], type list}
            }
        ),

    #"Identify Duplicates" =
        Table.SelectRows(
            #"Group by Line ID",
            each [Occurrences] > 1
        ),

    #"Expand Notes" =
        Table.ExpandListColumn(
            #"Identify Duplicates",
            "Notes"
        )
in
    #"Expand Notes";

shared qa_UnmatchedNoteLineIDs = let
    Source = stg_Notes,

    #"Exclude Missing Line IDs" =
        Table.SelectRows(
            Source,
            each not fnIsMissing([LineID])
        ),

    #"Identify Unmatched Line IDs" =
        Table.NestedJoin(
            #"Exclude Missing Line IDs",
            {"LineID"},
            stg_Sales,
            {"LineID"},
            "Sales",
            JoinKind.LeftAnti
        ),

    #"Remove Helper Column" =
        Table.RemoveColumns(
            #"Identify Unmatched Line IDs",
            {"Sales"}
        )
in
    #"Remove Helper Column";

shared rpt_Sales = let
    Source = Table.NestedJoin(ctl_ValidatedSales, {"LineID"}, stg_Notes, {"LineID"}, "stg_Notes", JoinKind.LeftOuter),
    #"Added Custom" = Table.AddColumn(Source, "Note", each if fnIsMissing([LineID]) then null
else if Table.RowCount([stg_Notes]) = 1 then
    [stg_Notes]{0}[Note]
else null),
    #"Removed Columns" = Table.RemoveColumns(#"Added Custom",{"stg_Notes"}),
    #"Changed Type" = Table.TransformColumnTypes(#"Removed Columns",{{"Note", type text}}),
    #"Added Custom1" = Table.AddColumn(#"Changed Type", "NetSalesEUR", each [Quantity] * [UnitNetCents] / 100),
    #"Changed Type1" = Table.TransformColumnTypes(#"Added Custom1",{{"NetSalesEUR", Currency.Type}}),
    #"Added Custom2" = Table.AddColumn(#"Changed Type1", "UnitNetEUR", each [UnitNetCents] / 100),
    #"Changed Type2" = Table.TransformColumnTypes(#"Added Custom2",{{"UnitNetEUR", Currency.Type}}),
    #"Removed Columns1" = Table.RemoveColumns(#"Changed Type2",{"UnitNetCents"}),
    #"Reordered Columns" = Table.ReorderColumns(#"Removed Columns1",{"LineID", "OrderID", "OrderDate", "CustomerID", "ProductID", "Quantity", "UnitNetEUR", "NetSalesEUR", "Note", "Source.Name"})
in
    #"Reordered Columns";

shared ctl_SalesReady = let
    Source = ctl_QualityResults,

    // Identify critical rules

    CriticalRules = Table.SelectRows(
        Source,
        each [Severity] = "CRITICAL"
    ),

    // Validate severity configuration

    ValidSeverity = List.AllTrue(
        List.Transform(
            Source[Severity],
            each List.Contains(
                {"CRITICAL", "WARNING"},
                _
            )
        )
    ),

    // Evaluate sales readiness

    SalesReady =
        try
            not Table.IsEmpty(raw_Sales)
            and ValidSeverity
            and not Table.IsEmpty(CriticalRules)
            and List.AllTrue(
                List.Transform(
                    CriticalRules[Status],
                    each _ = "PASS"
                )
            )
        otherwise
            false
in
    SalesReady;

shared ctl_ValidatedSales = let
    Source = stg_Sales,

    #"Apply Data Quality Gate" =
        if ctl_SalesReady then
            Source
        else
            Table.FirstN(Source, 0)
in
    #"Apply Data Quality Gate";

shared ctl_SalesStatus = let
    Source = ctl_SalesReady,

    Status =
        if Source then "READY"
        else "BLOCKED",

    Result = #table(
        type table [SalesStatus = text],
        {{Status}}
    )
in
    Result;

shared ctl_ReportTotals = let
    Source = Table.Buffer(Table.SelectColumns(rpt_Sales, {"OrderID", "Quantity", "NetSalesEUR"})),

    TotalLines =
        Table.RowCount(Source),

    TotalOrders =
        List.Count(
            List.Distinct(Source[OrderID])
        ),

    TotalUnits =
        List.Sum(Source[Quantity]),

    TotalRevenue =
        List.Sum(
            Source[NetSalesEUR],
            Precision.Decimal
        ),

    Summary =
        #table(
            {"OrderLines", "Orders", "Units", "NetSalesEUR"},
            {
                {
                    TotalLines,
                    TotalOrders,
                    TotalUnits,
                    TotalRevenue
                }
            }
        ),

    #"Set Data Types" =
        Table.TransformColumnTypes(
    Summary,
    {
        {"OrderLines", Int64.Type},
        {"Orders", Int64.Type},
        {"Units", Int64.Type},
        {"NetSalesEUR", Currency.Type}
    }
)
in
    #"Set Data Types";

shared rpt_Reconciliation = let
    SalesReady =
        try ctl_SalesReady otherwise null,

    SourceTotals =
        try Table.SingleRow(
            Table.Buffer(rpt_ControlTotals)
        )
        otherwise null,

    ReportTotals =
        try Table.SingleRow(
            Table.Buffer(ctl_ReportTotals)
        )
        otherwise null,

    CompareMetric =
        (MetricName as text, FieldName as text) as list =>
        let
            SourceValue =
                if SalesReady = true then
                    try Record.Field(SourceTotals, FieldName)
                    otherwise null
                else null,

            ReportValue =
                if SalesReady = true then
                    try Record.Field(ReportTotals, FieldName)
                    otherwise null
                else null,

            Difference =
                if SourceValue = null or ReportValue = null
                then null
                else Number.Round(ReportValue - SourceValue, 4),

            Status =
                if SalesReady = false then "BLOCKED"
                else if Difference = null then "ERROR"
                else if Difference = 0 then "PASS"
                else "FAIL"
        in
            {
                MetricName,
                SourceValue,
                ReportValue,
                Difference,
                Status
            },

    Summary =
        #table(
            {
                "Metric",
                "SourceValue",
                "ReportValue",
                "Difference",
                "Status"
            },
            {
                CompareMetric("Order Lines", "OrderLines"),
                CompareMetric("Total Orders", "Orders"),
                CompareMetric("Total Units", "Units"),
                CompareMetric("Net Sales EUR", "NetSalesEUR")
            }
        ),

    #"Set Data Types" =
        Table.TransformColumnTypes(
            Summary,
            {
                {"Metric", type text},
                {"SourceValue", type number},
                {"ReportValue", type number},
                {"Difference", type number},
                {"Status", type text}
            }
        )
in
    #"Set Data Types";

shared test_QASchemas = let
    Queries = {
        {"Duplicate Line IDs", qa_DuplicateLineIDs},
        {"Missing Line IDs", qa_MissingLineIDs},
        {"Missing Required IDs", qa_MissingRequiredIDs},
        {"Invalid Quantity", qa_InvalidQuantity},
        {"Invalid Unit Price", qa_InvalidUnitPrice},
        {"Invalid Order Date", qa_InvalidOrderDate},
        {"Missing Note Line IDs", qa_MissingNoteLineIDs},
        {"Duplicate Note Line IDs", qa_DuplicateNoteLineIDs},
        {"Unmatched Note Line IDs", qa_UnmatchedNoteLineIDs}
    },

    Result = Table.FromRows(
        List.Transform(
            Queries,
            each {
                _{0},
                try Text.Combine(
                    Table.ColumnNames(_{1}), ", "
                ) otherwise "ERROR"
            }
        ),
        type table [
            QualityCheck = text,
            Columns = text
        ]
    )
in
    Result;

shared fnBuildExceptions = (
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
    Result;

shared test_fnBuildExceptions = let
    // Test Data

    SalesData = #table(
        {"Source.Name", "LineID", "OrderID", "Quantity"},
        {
            {"Sales_Test.txt", "L001", "O001", -5}
        }
    ),

    MissingData = #table(
        {"LineID", "MissingFields"},
        {
            {"L002", "CustomerID, ProductID"}
        }
    ),

    DuplicateNotes = #table(
        {"LineID", "Occurrences", "Notes"},
        {
            {"L003", 2, "First note"},
            {"L003", 2, "Second note"}
        }
    ),

    SingleNote = #table(
        {"LineID", "Note"},
        {
            {"L004", "Test note"}
        }
    ),

    EmptyData = #table(
        {"LineID", "Quantity"},
        {}
    ),

    // Execute Function

    SalesResult = fnBuildExceptions(
        SalesData,
        "Invalid Quantity",
        "CRITICAL",
        "Quantity",
        "Sales"
    ),

    MissingResult = fnBuildExceptions(
        MissingData,
        "Missing Required IDs",
        "CRITICAL",
        "MissingFields",
        "Sales"
    ),

    DuplicateResult = fnBuildExceptions(
        DuplicateNotes,
        "Duplicate Note Line IDs",
        "WARNING",
        "LineID",
        "Notes"
    ),

    NoteResult = fnBuildExceptions(
        SingleNote,
        "Unmatched Note Line IDs",
        "WARNING",
        "LineID",
        "Notes"
    ),

    EmptyResult = fnBuildExceptions(
        EmptyData,
        "Invalid Quantity",
        "CRITICAL",
        "Quantity",
        "Sales"
    ),

    // Test Cases

    Tests = #table(
        {"Test", "Expected", "Actual"},
        {
            {"Sales row count", 1,
                Table.RowCount(SalesResult)},

            {"Correct severity", "CRITICAL",
                SalesResult{0}[Severity]},

            {"Correct source file", "Sales_Test.txt",
                SalesResult{0}[SourceFile]},

            {"Correct Line ID", "L001",
                SalesResult{0}[LineID]},

            {"Invalid value conversion", "-5",
                SalesResult{0}[InvalidValue]},

            {"Missing fields description", "CustomerID, ProductID",
                MissingResult{0}[Field]},

            {"Missing value remains null", null,
                MissingResult{0}[InvalidValue]},

            {"Duplicate rows preserved", 2,
                Table.RowCount(DuplicateResult)},

            {"Duplicate occurrences", 2,
                DuplicateResult{0}[Occurrences]},

            {"Expanded note preserved", "First note",
                DuplicateResult{0}[Note]},

            {"Single note preserved", "Test note",
                NoteResult{0}[Note]},

            {"Empty table handled", 0,
                Table.RowCount(EmptyResult)}
        }
    ),

    Result = Table.AddColumn(
        Tests,
        "Result",
        each
            try
                if [Expected] = [Actual]
                then "PASS"
                else "FAIL"
            otherwise "ERROR",
        type text
    )
in
    Result;

shared rpt_Exceptions = let
    Source = ctl_QualityRules,

    // Convert registry into a list of rules

    Rules = Table.ToRecords(Source),

    // Generate exceptions dynamically

    ExceptionTables = List.Transform(
        Rules,
        (Rule as record) =>
            fnBuildExceptions(
                Rule[GetRows](),
                Rule[QualityCheck],
                Rule[Severity],
                Rule[FieldName],
                Rule[DataSource]
            )
    ),

    // Combine all exception tables

    CombinedExceptions = Table.Combine(
        ExceptionTables
    ),

    // Sort exceptions by priority

    SortedExceptions = Table.Sort(
        CombinedExceptions,
        {
            {"Severity", Order.Ascending},
            {"QualityCheck", Order.Ascending},
            {"LineID", Order.Ascending}
        }
    )
in
    SortedExceptions;

shared fnReadMaster = // Use the existing single-cell SalesFolderPath. Only the two sibling master files are allowed.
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
;

shared stg_Customers = let
    Customers = fnReadMaster(
        "Customers.txt",
        {"CustomerID", "CustomerName", "Region", "SalesChannel", "CustomerStatus"},
        "CustomerID"
    )
in
    Customers
;

shared stg_Products = let
    Products = fnReadMaster(
        "Products.txt",
        {"ProductID", "ProductName", "Category", "Brand", "StandardPriceCents", "ProductStatus"},
        "ProductID"
    ),
    ParseCents = (v as nullable text) as number =>
        if v = null or v = "" or Text.Select(v, {"0".."9"}) <> v then
            error Error.Record("StandardPrice", "Expected whole euro cents.", v)
        else if Int64.From(v, "en-US") <= 0 then
            error Error.Record("StandardPrice", "Expected a positive amount.", v)
        else Int64.From(v, "en-US"),
    Typed = Table.TransformColumns(Products, {{"StandardPriceCents", ParseCents, Int64.Type}})
in
    Typed
;

shared test_SalesWithMasters = let
    // Merge Customer Master

    CustomersJoined = Table.NestedJoin(
        stg_Sales,
        {"CustomerID"},
        stg_Customers,
        {"CustomerID"},
        "Customer",
        JoinKind.LeftOuter
    ),

    CustomerDetails = Table.ExpandTableColumn(
        CustomersJoined,
        "Customer",
        {"CustomerName", "Region", "SalesChannel", "CustomerStatus"}
    ),

    // Merge Product Master

    ProductsJoined = Table.NestedJoin(
        CustomerDetails,
        {"ProductID"},
        stg_Products,
        {"ProductID"},
        "Product",
        JoinKind.LeftOuter
    ),

    Details = Table.ExpandTableColumn(
        ProductsJoined,
        "Product",
        {
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        },
        {
            "MatchedProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        }
    ),

    // Master Data Validation

    Validation = Table.AddColumn(
        Details,
        "MasterCheck",
        each
            let
                HasProduct = [MatchedProductID] <> null,

                Price =
                    try [StandardPriceCents]
                    otherwise null,

                Issues = List.RemoveNulls({

                    // Customer Validation

                    if [CustomerName] = null
                        or [CustomerName] = ""
                    then "CHECK CUSTOMER"
                    else if [CustomerStatus] <> "ACTIVE"
                    then "CHECK CUSTOMER STATUS"
                    else null,

                    // Product Existence

                    if not HasProduct
                        or [ProductName] = null
                        or [ProductName] = ""
                    then "CHECK PRODUCT"
                    else null,

                    // Product Status

                    if HasProduct
                        and [ProductStatus] <> "ACTIVE"
                    then "CHECK PRODUCT STATUS"
                    else null,

                    // Standard Price Validation

                    if not HasProduct then null
                    else if Price = null or Price <= 0
                    then "CHECK STANDARD PRICE"
                    else null
                })
            in
                if List.IsEmpty(Issues)
                then "PASS"
                else Text.Combine(Issues, ", "),
        type text
    ),

    // Remove temporary matching field

    Check = Table.RemoveColumns(
        Validation,
        {"MatchedProductID"}
    )
in
    Check;

shared stg_SalesWithMasters = let
    Source = stg_Sales,

    // Merge Customer Master

    CustomersJoined = Table.NestedJoin(
        Source,
        {"CustomerID"},
        stg_Customers,
        {"CustomerID"},
        "Customer",
        JoinKind.LeftOuter
    ),

    CustomerDetails = Table.ExpandTableColumn(
        CustomersJoined,
        "Customer",
        {
            "CustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "CustomerStatus"
        },
        {
            "MatchedCustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "CustomerStatus"
        }
    ),

    // Merge Product Master

    ProductsJoined = Table.NestedJoin(
        CustomerDetails,
        {"ProductID"},
        stg_Products,
        {"ProductID"},
        "Product",
        JoinKind.LeftOuter
    ),

    ProductDetails = Table.ExpandTableColumn(
        ProductsJoined,
        "Product",
        {
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        },
        {
            "MatchedProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        }
    )
in
    ProductDetails;

shared qa_MissingCustomerReference = let
    Source = stg_SalesWithMasters,

    #"Identify Missing Customer References" =
        Table.SelectRows(
            Source,
            each
                not fnIsMissing([CustomerID])
                and [MatchedCustomerID] = null
        )
in
    #"Identify Missing Customer References";

shared qa_MissingProductReference = let
    Source = stg_SalesWithMasters,

    #"Identify Missing Product References" =
        Table.SelectRows(
            Source,
            each
                not fnIsMissing([ProductID])
                and [MatchedProductID] = null
        )
in
    #"Identify Missing Product References";

shared qa_InactiveCustomer = let
    Source = stg_SalesWithMasters,

    #"Identify Inactive Customers" =
        Table.SelectRows(
            Source,
            each
                [MatchedCustomerID] <> null
                and [CustomerStatus] = "INACTIVE"
        )
in
    #"Identify Inactive Customers";

shared qa_InactiveProduct = let
    Source = stg_SalesWithMasters,

    #"Identify Inactive Products" =
        Table.SelectRows(
            Source,
            each
                [MatchedProductID] <> null
                and [ProductStatus] = "INACTIVE"
        )
in
    #"Identify Inactive Products";

shared qa_InvalidStandardPrice = let
    Source = stg_SalesWithMasters,

    #"Identify Invalid Standard Prices" =
        Table.SelectRows(
            Source,
            each
                let
                    Price =
                        try [StandardPriceCents]
                        otherwise null
                in
                    [MatchedProductID] <> null
                    and (
                        Price = null
                        or Price <= 0
                    )
        )
in
    #"Identify Invalid Standard Prices";

shared ctl_QualityRules = let
    // Centralized Quality Rule Registry

    SalesCount = Table.RowCount(raw_Sales),
    NotesCount = Table.RowCount(stg_Notes),
    Rules = #table(
        type table [
            QualityCheck = text,
            Severity = text,
            DataSource = text,
            FieldName = text,
            GetRows = function,
            GetTotalRows = function
        ],
        {
            // Sales Quality Rules

            {
                "Duplicate Line IDs",
                "CRITICAL",
                "Sales",
                "LineID",
                () => qa_DuplicateLineIDs,
                () => SalesCount
            },

            {
                "Missing Line IDs",
                "CRITICAL",
                "Sales",
                "LineID",
                () => qa_MissingLineIDs,
                () => SalesCount
            },

            {
                "Missing Required IDs",
                "CRITICAL",
                "Sales",
                "MissingFields",
                () => qa_MissingRequiredIDs,
                () => SalesCount
            },

            {
                "Invalid Quantity",
                "CRITICAL",
                "Sales",
                "Quantity",
                () => qa_InvalidQuantity,
                () => SalesCount
            },

            {
                "Invalid Unit Price",
                "CRITICAL",
                "Sales",
                "UnitNetCents",
                () => qa_InvalidUnitPrice,
                () => SalesCount
            },

            {
                "Invalid Order Date",
                "CRITICAL",
                "Sales",
                "OrderDate",
                () => qa_InvalidOrderDate,
                () => SalesCount
            },

            // Master Data Quality Rules

            {
                "Missing Customer Reference",
                "CRITICAL",
                "Master Data",
                "CustomerID",
                () => qa_MissingCustomerReference,
                () => SalesCount
            },

            {
                "Missing Product Reference",
                "CRITICAL",
                "Master Data",
                "ProductID",
                () => qa_MissingProductReference,
                () => SalesCount
            },

            {
                "Inactive Customer",
                "WARNING",
                "Master Data",
                "CustomerStatus",
                () => qa_InactiveCustomer,
                () => SalesCount
            },

            {
                "Inactive Product",
                "WARNING",
                "Master Data",
                "ProductStatus",
                () => qa_InactiveProduct,
                () => SalesCount
            },

            {
                "Invalid Standard Price",
                "WARNING",
                "Master Data",
                "StandardPriceCents",
                () => qa_InvalidStandardPrice,
                () => SalesCount
            },

            // Notes Quality Rules

            {
                "Missing Note Line IDs",
                "WARNING",
                "Notes",
                "LineID",
                () => qa_MissingNoteLineIDs,
                () => NotesCount
            },

            {
                "Duplicate Note Line IDs",
                "WARNING",
                "Notes",
                "LineID",
                () => qa_DuplicateNoteLineIDs,
                () => NotesCount
            },

            {
                "Unmatched Note Line IDs",
                "WARNING",
                "Notes",
                "LineID",
                () => qa_UnmatchedNoteLineIDs,
                () => NotesCount
            }
        }
    )
in
    Rules;

shared test_QualityRuleRegistry = let
    Source = ctl_QualityRules,

    // Execute registered validation functions

    AddAffectedRows = Table.AddColumn(
        Source,
        "AffectedRows",
        each try Table.RowCount([GetRows]())
            otherwise null,
        Int64.Type
    ),

    AddTotalRows = Table.AddColumn(
        AddAffectedRows,
        "TotalRows",
        each try [GetTotalRows]()
            otherwise null,
        Int64.Type
    ),

    // Compare with existing report

    AddResult = Table.AddColumn(
        AddTotalRows,
        "Result",
        each
            try
                let
                    CheckName = [QualityCheck],

                    Expected =
                        test_LegacyQualitySummary{
                            [QualityCheck = CheckName]
                        }
                in
                    if [AffectedRows] = null
                        or [TotalRows] = null
                    then "ERROR"

                    else if
                        [AffectedRows] = Expected[AffectedRows]
                        and [TotalRows] = Expected[TotalRows]
                    then "PASS"

                    else "FAIL"
            otherwise "ERROR",
        type text
    ),

    Result = Table.SelectColumns(
        AddResult,
        {
            "QualityCheck",
            "Severity",
            "AffectedRows",
            "TotalRows",
            "Result"
        }
    )
in
    Result;

shared ctl_QualityResults = let
    Source = ctl_QualityRules,

    // Execute validation rules

    AddAffectedRows = Table.AddColumn(
        Source,
        "AffectedRows",
        each
            try Table.RowCount([GetRows]())
            otherwise null,
        Int64.Type
    ),

    // Calculate population size

    AddTotalRows = Table.AddColumn(
        AddAffectedRows,
        "TotalRows",
        each
            try [GetTotalRows]()
            otherwise null,
        Int64.Type
    ),

    // Evaluate quality status

    AddStatus = Table.AddColumn(
        AddTotalRows,
        "Status",
        each
            if [AffectedRows] = null
                or [TotalRows] = null
            then "ERROR"

            else if [TotalRows] = 0
            then "NO DATA"

            else if [AffectedRows] = 0
            then "PASS"

            else "FAIL",
        type text
    ),

    // Select reporting fields

    Result = Table.SelectColumns(
        AddStatus,
        {
            "QualityCheck",
            "Severity",
            "DataSource",
            "FieldName",
            "AffectedRows",
            "TotalRows",
            "Status"
        }
    )
in
    Result;

shared test_LegacyQualitySummary = let
    TotalSalesRows =
        try Table.RowCount(raw_Sales) otherwise null,

    TotalNotesRows =
        try Table.RowCount(stg_Notes) otherwise null,

    Source = #table(
        {"QualityCheck", "AffectedRows", "TotalRows"},
        {
            // Sales Quality Checks

            {"Duplicate Line IDs",
                try Table.RowCount(qa_DuplicateLineIDs) otherwise null,
                TotalSalesRows},

            {"Missing Line IDs",
                try Table.RowCount(qa_MissingLineIDs) otherwise null,
                TotalSalesRows},

            {"Missing Required IDs",
                try Table.RowCount(qa_MissingRequiredIDs) otherwise null,
                TotalSalesRows},

            {"Invalid Quantity",
                try Table.RowCount(qa_InvalidQuantity) otherwise null,
                TotalSalesRows},

            {"Invalid Unit Price",
                try Table.RowCount(qa_InvalidUnitPrice) otherwise null,
                TotalSalesRows},

            {"Invalid Order Date",
                try Table.RowCount(qa_InvalidOrderDate) otherwise null,
                TotalSalesRows},

                        // Master Data Quality Checks

            {"Missing Customer Reference",
                try Table.RowCount(qa_MissingCustomerReference)
                otherwise null,
                TotalSalesRows},

            {"Missing Product Reference",
                try Table.RowCount(qa_MissingProductReference)
                otherwise null,
                TotalSalesRows},

            {"Inactive Customer",
                try Table.RowCount(qa_InactiveCustomer)
                otherwise null,
                TotalSalesRows},

            {"Inactive Product",
                try Table.RowCount(qa_InactiveProduct)
                otherwise null,
                TotalSalesRows},

            {"Invalid Standard Price",
                try Table.RowCount(qa_InvalidStandardPrice)
                otherwise null,
                TotalSalesRows},

            // Notes Quality Checks

            {"Missing Note Line IDs",
                try Table.RowCount(qa_MissingNoteLineIDs) otherwise null,
                TotalNotesRows},

            {"Duplicate Note Line IDs",
                try Table.RowCount(qa_DuplicateNoteLineIDs) otherwise null,
                TotalNotesRows},

            {"Unmatched Note Line IDs",
                try Table.RowCount(qa_UnmatchedNoteLineIDs) otherwise null,
                TotalNotesRows}
        }
    ),

    #"Set Data Types" =
        Table.TransformColumnTypes(
            Source,
            {
                {"QualityCheck", type text},
                {"AffectedRows", Int64.Type},
                {"TotalRows", Int64.Type}
            }
        ),

    #"Add Status" =
        Table.AddColumn(
            #"Set Data Types",
            "Status",
            each
                if [TotalRows] = null or [AffectedRows] = null
                    then "ERROR"
                else if [TotalRows] = 0 then "NO DATA"
                else if [AffectedRows] = 0 then "PASS"
                else "FAIL",
            type text
        )
in
    #"Add Status";

shared test_LegacyExceptions = let
    // Sales Exceptions

    DuplicateLineIDs = fnBuildExceptions(
        qa_DuplicateLineIDs,
        "Duplicate Line IDs",
        "CRITICAL",
        "LineID",
        "Sales"
    ),

    MissingLineIDs = fnBuildExceptions(
        qa_MissingLineIDs,
        "Missing Line IDs",
        "CRITICAL",
        "LineID",
        "Sales"
    ),

    MissingRequiredIDs = fnBuildExceptions(
        qa_MissingRequiredIDs,
        "Missing Required IDs",
        "CRITICAL",
        "MissingFields",
        "Sales"
    ),

    InvalidQuantity = fnBuildExceptions(
        qa_InvalidQuantity,
        "Invalid Quantity",
        "CRITICAL",
        "Quantity",
        "Sales"
    ),

    InvalidUnitPrice = fnBuildExceptions(
        qa_InvalidUnitPrice,
        "Invalid Unit Price",
        "CRITICAL",
        "UnitNetCents",
        "Sales"
    ),

    InvalidOrderDate = fnBuildExceptions(
        qa_InvalidOrderDate,
        "Invalid Order Date",
        "CRITICAL",
        "OrderDate",
        "Sales"
    ),

        // Master Data Exceptions

    MissingCustomerReference = fnBuildExceptions(
        qa_MissingCustomerReference,
        "Missing Customer Reference",
        "CRITICAL",
        "CustomerID",
        "Master Data"
    ),

    MissingProductReference = fnBuildExceptions(
        qa_MissingProductReference,
        "Missing Product Reference",
        "CRITICAL",
        "ProductID",
        "Master Data"
    ),

    InactiveCustomer = fnBuildExceptions(
        qa_InactiveCustomer,
        "Inactive Customer",
        "WARNING",
        "CustomerStatus",
        "Master Data"
    ),

    InactiveProduct = fnBuildExceptions(
        qa_InactiveProduct,
        "Inactive Product",
        "WARNING",
        "ProductStatus",
        "Master Data"
    ),

    InvalidStandardPrice = fnBuildExceptions(
        qa_InvalidStandardPrice,
        "Invalid Standard Price",
        "WARNING",
        "StandardPriceCents",
        "Master Data"
    ),

    // Notes Exceptions

    MissingNoteLineIDs = fnBuildExceptions(
        qa_MissingNoteLineIDs,
        "Missing Note Line IDs",
        "WARNING",
        "LineID",
        "Notes"
    ),

    DuplicateNoteLineIDs = fnBuildExceptions(
        qa_DuplicateNoteLineIDs,
        "Duplicate Note Line IDs",
        "WARNING",
        "LineID",
        "Notes"
    ),

    UnmatchedNoteLineIDs = fnBuildExceptions(
        qa_UnmatchedNoteLineIDs,
        "Unmatched Note Line IDs",
        "WARNING",
        "LineID",
        "Notes"
    ),

    // Combine all exceptions

        CombinedExceptions = Table.Combine(
        {
            DuplicateLineIDs,
            MissingLineIDs,
            MissingRequiredIDs,
            InvalidQuantity,
            InvalidUnitPrice,
            InvalidOrderDate,
            MissingCustomerReference,
            MissingProductReference,
            InactiveCustomer,
            InactiveProduct,
            InvalidStandardPrice,
            MissingNoteLineIDs,
            DuplicateNoteLineIDs,
            UnmatchedNoteLineIDs
        }
    ),

    // Sort by severity and quality check

    #"Sorted Exceptions" = Table.Sort(
        CombinedExceptions,
        {
            {"Severity", Order.Ascending},
            {"QualityCheck", Order.Ascending},
            {"LineID", Order.Ascending}
        }
    )
in
    #"Sorted Exceptions";

shared test_ExceptionRegression = let
    // Original and refactored implementations

    Legacy = test_LegacyExceptions,
    Current = rpt_Exceptions,

    // Compare column names and order

    LegacyColumns = Table.ColumnNames(Legacy),
    CurrentColumns = Table.ColumnNames(Current),

    SameSchema = LegacyColumns = CurrentColumns,

    // Compare row counts

    LegacyCount = Table.RowCount(Legacy),
    CurrentCount = Table.RowCount(Current),

    // Identify differences across all columns

    LegacyTagged = Table.AddColumn(
        Legacy,
        "__Delta",
        each 1,
        Int64.Type
    ),

    CurrentTagged = Table.AddColumn(
        Current,
        "__Delta",
        each -1,
        Int64.Type
    ),

    Combined = Table.Combine(
        {LegacyTagged, CurrentTagged}
    ),

    Grouped = Table.Group(
        Combined,
        LegacyColumns,
        {
            {
                "Difference",
                each List.Sum([__Delta]),
                Int64.Type
            }
        }
    ),

    Differences = Table.SelectRows(
        Grouped,
        each [Difference] <> 0
    ),

    DifferenceCount = Table.RowCount(Differences),

    // Regression test results

    Tests = #table(
        {"Test", "Expected", "Actual"},
        {
            {
                "Column count",
                Table.ColumnCount(Legacy),
                Table.ColumnCount(Current)
            },
            {
                "Column names and order",
                true,
                SameSchema
            },
            {
                "Row count",
                LegacyCount,
                CurrentCount
            },
            {
                "Record differences",
                0,
                DifferenceCount
            }
        }
    ),

    Result = Table.AddColumn(
        Tests,
        "Result",
        each
            try
                if [Expected] = [Actual]
                then "PASS"
                else "FAIL"
            otherwise "ERROR",
        type text
    )
in
    Result;
