extension YAML.Present.Implementation {
    struct Place {
        let parent: Int
        let depth: Int
        var isInline = false
        var isFlow = false
        var isItem = false
        var isKey = false
    }
}
