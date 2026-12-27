extension YAML.Parse.Implementation {
    struct Block {
        let parent: Int
        let depth: UInt
        var inline: Bool
        let compact: Bool
        var properties = Properties()
    }
}
