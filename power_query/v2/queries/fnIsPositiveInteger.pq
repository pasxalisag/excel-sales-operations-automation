(value as any) as logical =>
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
    IsValid
