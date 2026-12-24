(results as table, salesRows as number) as logical =>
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
    Ready
