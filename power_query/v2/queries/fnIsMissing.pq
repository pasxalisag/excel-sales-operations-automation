(value as nullable text) as logical =>
    value = null or Text.Trim(value) = ""
