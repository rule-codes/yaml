extension YAML.Parse.Implementation {
    struct Block {
        let parent: Int
        let depth: Int
        var inline: Bool
        let compact: Bool
        var properties = Properties()
    }
}
