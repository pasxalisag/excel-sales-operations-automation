section Section1;

shared cfg_Settings = let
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
    Settings;

shared fnReadSales = (Settings as record) as table =>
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
    Combined;

shared test_Performance = let
    // Execute central processing

    Result = fnProcessSales(
        cfg_Settings,
        cfg_QualityRules
    ),

    // Identify report types

    AddReportType =
        (InputTable as table, ReportName as text) as table =>
            Table.AddColumn(
                InputTable,
                "ReportType",
                each ReportName,
                type text
            ),

    // Prepare individual outputs

    Sales = AddReportType(
        Result[Sales],
        "SALES"
    ),

    Quality = AddReportType(
        Result[Quality],
        "QUALITY"
    ),

    Exceptions = AddReportType(
        Result[Exceptions],
        "EXCEPTIONS"
    ),

    Reconciliation = AddReportType(
        Result[Reconciliation],
        "RECONCILIATION"
    ),

    Status = #table(
        type table [
            ReportType = text,
            SalesStatus = text
        ],
        {
            {"STATUS", Result[SalesStatus]}
        }
    ),

    // Combine all outputs

    Combined = Table.Combine({
        Sales,
        Quality,
        Exceptions,
        Reconciliation,
        Status
    }),

    // Move report identifier to first column

    Output = Table.ReorderColumns(
        Combined,
        {"ReportType"} &
        List.RemoveItems(
            Table.ColumnNames(Combined),
            {"ReportType"}
        )
    )
in
    Output;

shared fnReadMaster = (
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
    Result;

shared fnEnrichSales = (
    Sales as table,
    Customers as table,
    Products as table
) as table =>

let
    CustomersJoined = Table.NestedJoin(
        Sales,
        {"CustomerID"},
        Customers,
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

    ProductsJoined = Table.NestedJoin(
        CustomerDetails,
        {"ProductID"},
        Products,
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

shared fnIsMissing = (value as nullable text) as logical =>
    value = null or Text.Trim(value) = "";

shared fnIsPositiveInteger = (value as any) as logical =>
let
    RawText =
        try Text.Trim(Text.From(value, "en-US"))
        otherwise null,

    IsValid =
        if RawText = null or RawText = "" then
            false
        else
            Text.Select(RawText, {"0".."9"}) = RawText
            and (
                try Int64.From(RawText, "en-US") > 0
                otherwise false
            )
in
    IsValid;

shared fnValidateSales = (Sales as table) as table =>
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
    IssueCount;

shared fnValidateMasters = (Sales as table) as table =>
let
    Validation = Table.AddColumn(
        Sales,
        "MasterIssues",
        each
            let
                HasCustomer =
                    [MatchedCustomerID] <> null,

                HasProduct =
                    [MatchedProductID] <> null,

                ValidPrice =
                    try fnIsPositiveInteger(
                        [StandardPriceCents]
                    )
                    otherwise false,

                Issues = List.RemoveNulls({

                    if not fnIsMissing([CustomerID])
                        and not HasCustomer then
                        "Missing Customer Reference"
                    else null,

                    if not fnIsMissing([ProductID])
                        and not HasProduct then
                        "Missing Product Reference"
                    else null,

                    if HasCustomer
                        and [CustomerStatus] = "INACTIVE" then
                        "Inactive Customer"
                    else null,

                    if HasProduct
                        and [ProductStatus] = "INACTIVE" then
                        "Inactive Product"
                    else null,

                    if HasProduct
                        and not ValidPrice then
                        "Invalid Standard Price"
                    else null
                })
            in
                Issues,
        type list
    ),

    IssueCount = Table.AddColumn(
        Validation,
        "MasterIssueCount",
        each List.Count([MasterIssues]),
        Int64.Type
    )
in
    IssueCount;

shared fnValidateNotes = (Notes as table, Sales as table) as table =>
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
    IssueCount;

shared cfg_QualityRules = let
    Rules = #table(
        type table [
            QualityCheck = text,
            Severity = text,
            DataSource = text,
            FieldName = text
        ],
        {
            // Sales

            {"Duplicate Line IDs",
             "CRITICAL", "Sales", "LineID"},

            {"Missing Line IDs",
             "CRITICAL", "Sales", "LineID"},

            {"Missing Required IDs",
             "CRITICAL", "Sales", "MissingFields"},

            {"Invalid Quantity",
             "CRITICAL", "Sales", "Quantity"},

            {"Invalid Unit Price",
             "CRITICAL", "Sales", "UnitNetCents"},

            {"Invalid Order Date",
             "CRITICAL", "Sales", "OrderDate"},

            // Master Data

            {"Missing Customer Reference",
             "CRITICAL", "Master Data", "CustomerID"},

            {"Missing Product Reference",
             "CRITICAL", "Master Data", "ProductID"},

            {"Inactive Customer",
             "WARNING", "Master Data", "CustomerStatus"},

            {"Inactive Product",
             "WARNING", "Master Data", "ProductStatus"},

            {"Invalid Standard Price",
             "WARNING", "Master Data", "StandardPriceCents"},

            // Notes

            {"Missing Note Line IDs",
             "WARNING", "Notes", "LineID"},

            {"Duplicate Note Line IDs",
             "WARNING", "Notes", "LineID"},

            {"Unmatched Note Line IDs",
             "WARNING", "Notes", "LineID"}
        }
    )
in
    Rules;

shared fnQualitySummary = (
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
    AddStatus;

shared fnQualityGate = (results as table, salesRows as number) as logical =>
let
    Ready = try (
        salesRows > 0
        and Table.HasColumns(
            results,
            {"Severity", "Status"}
        )
        and List.AllTrue(
            List.Transform(
                results[Severity],
                each List.Contains(
                    {"CRITICAL", "WARNING"},
                    _
                )
            )
        )
        and (
            let
                Critical = Table.SelectRows(
                    results,
                    each [Severity] = "CRITICAL"
                )
            in
                not Table.IsEmpty(Critical)
                and List.AllTrue(
                    List.Transform(
                        Critical[Status],
                        each _ = "PASS"
                    )
                )
        )
    ) otherwise false
in
    Ready;

shared fnBuildExceptions = // One row per flagged input row. Supply the output of a validation query.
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
;

shared fnExceptionReport = (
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
    Sorted;

shared fnPrepareReport = (
    Sales as table,
    SalesReady as logical
) as table =>

let
    // Apply quality gate

    Validated =
        if SalesReady then
            Sales
        else
            Table.FirstN(Sales, 0),

    // Apply data types

    Typed = Table.TransformColumnTypes(
        Validated,
        {
            {"LineID", type text},
            {"OrderID", type text},
            {"OrderDate", type date},
            {"CustomerID", type text},
            {"ProductID", type text},
            {"Quantity", Int64.Type},
            {"UnitNetCents", Int64.Type}
        },
        "en-US"
    ),

    // Calculate unit price

    UnitPrice = Table.AddColumn(
        Typed,
        "UnitNetEUR",
        each [UnitNetCents] / 100,
        Currency.Type
    ),

    // Calculate net sales

    Revenue = Table.AddColumn(
        UnitPrice,
        "NetSalesEUR",
        each [Quantity] * [UnitNetCents] / 100,
        Currency.Type
    ),

    // Select reporting columns

    Result = Table.SelectColumns(
        Revenue,
        {
            "LineID",
            "OrderID",
            "OrderDate",
            "CustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "Quantity",
            "UnitNetEUR",
            "NetSalesEUR",
            "Note",
            "Source.Name"
        }
    )
in
    Result;

shared fnReconcile = (
    Sales as table,
    Report as table,
    SalesReady as logical
) as table =>

let
    // Prepare source data

    SourceData = Table.TransformColumnTypes(
        Table.SelectColumns(
            Sales,
            {"OrderID", "Quantity", "UnitNetCents"}
        ),
        {
            {"Quantity", Int64.Type},
            {"UnitNetCents", Int64.Type}
        },
        "en-US"
    ),

    // Calculate source totals

    SourceTotals = [
        OrderLines = Table.RowCount(SourceData),

        Orders = List.Count(
            List.Distinct(SourceData[OrderID])
        ),

        Units = List.Sum(SourceData[Quantity]),

        NetSalesEUR = List.Sum(
            List.Transform(
                Table.ToRecords(SourceData),
                each [Quantity] * [UnitNetCents]
            ),
            Precision.Decimal
        ) / 100
    ],

    // Calculate report totals

    ReportTotals = [
        OrderLines = Table.RowCount(Report),

        Orders = List.Count(
            List.Distinct(Report[OrderID])
        ),

        Units = List.Sum(Report[Quantity]),

        NetSalesEUR = List.Sum(
            Report[NetSalesEUR],
            Precision.Decimal
        )
    ],

    // Compare individual metrics

    CompareMetric =
        (Metric as text, Field as text) as list =>
        let
            SourceValue =
                if SalesReady then
                    try Record.Field(SourceTotals, Field)
                    otherwise null
                else null,

            ReportValue =
                if SalesReady then
                    try Record.Field(ReportTotals, Field)
                    otherwise null
                else null,

            Difference =
                if SourceValue = null
                    or ReportValue = null
                then null
                else Number.Round(
                    ReportValue - SourceValue,
                    4
                ),

            Status =
                if not SalesReady then "BLOCKED"
                else if Difference = null then "ERROR"
                else if Difference = 0 then "PASS"
                else "FAIL"
        in
            {
                Metric,
                SourceValue,
                ReportValue,
                Difference,
                Status
            },

    // Build reconciliation report

    Result = #table(
        type table [
            Metric = text,
            SourceValue = nullable number,
            ReportValue = nullable number,
            Difference = nullable number,
            Status = text
        ],
        {
            CompareMetric("Order Lines", "OrderLines"),
            CompareMetric("Total Orders", "Orders"),
            CompareMetric("Total Units", "Units"),
            CompareMetric("Net Sales EUR", "NetSalesEUR")
        }
    )
in
    Result;

shared fnProcessSales = (Settings as record, Rules as table) as record =>

let
    // Import sales

    Sales = fnReadSales(Settings),

    // Import customers

    Customers = fnReadMaster(
        Settings,
        "Customers.txt",
        {
            "CustomerID",
            "CustomerName",
            "Region",
            "SalesChannel",
            "CustomerStatus"
        },
        "CustomerID"
    ),

    // Import products

    Products = fnReadMaster(
        Settings,
        "Products.txt",
        {
            "ProductID",
            "ProductName",
            "Category",
            "Brand",
            "StandardPriceCents",
            "ProductStatus"
        },
        "ProductID"
    ),

    // Enrich sales

    Enriched = fnEnrichSales(
        Sales,
        Customers,
        Products
    ),

    // Validate data

    SalesValidated = fnValidateSales(Enriched),

    MastersValidated = fnValidateMasters(
        SalesValidated
    ),

    ValidatedNotes = fnValidateNotes(
        Settings[Notes],
        Sales
    ),

    // Calculate quality results

    QualitySummary = fnQualitySummary(
        MastersValidated,
        ValidatedNotes,
        Rules
    ),

    SalesReady = fnQualityGate(
        QualitySummary,
        Table.RowCount(Sales)
    ),

    // Generate exceptions

    Exceptions = fnExceptionReport(
        MastersValidated,
        ValidatedNotes,
        Rules
    ),

    // Attach valid notes

    ValidNotes = Table.SelectRows(
        ValidatedNotes,
        each [NoteIssueCount] = 0
    ),

    NotesJoined = Table.NestedJoin(
        MastersValidated,
        {"LineID"},
        ValidNotes,
        {"LineID"},
        "NotesData",
        JoinKind.LeftOuter
    ),

    Final = Table.ExpandTableColumn(
        NotesJoined,
        "NotesData",
        {"Note"},
        {"Note"}
    ),

    // Prepare sales report

    SalesReport = fnPrepareReport(
        Final,
        SalesReady
    ),

    // Reconcile financial metrics

    Reconciliation = fnReconcile(
        Sales,
        SalesReport,
        SalesReady
    ),

    // Return processing results

    Output = [
        Sales = SalesReport,
        Quality = QualitySummary,
        Exceptions = Exceptions,
        Reconciliation = Reconciliation,
        SalesStatus =
            if SalesReady
            then "READY"
            else "BLOCKED"
    ]
in
    Output;