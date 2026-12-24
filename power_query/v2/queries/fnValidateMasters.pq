(Sales as table) as table =>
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
    IssueCount
