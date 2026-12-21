let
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
