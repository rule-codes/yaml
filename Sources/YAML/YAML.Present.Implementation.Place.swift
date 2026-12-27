extension YAML.Present.Implementation {
    struct Place {
        let parent: Int
        let depth: UInt
        var isInline = false
        var isFlow = false
        var isItem = false
        var isKey = false
    }
}
