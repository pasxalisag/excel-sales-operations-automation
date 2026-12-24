let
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
    Rules
