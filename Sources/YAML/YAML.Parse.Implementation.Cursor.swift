internal import YAML_Standard

extension YAML.Parse.Implementation {
    struct Cursor {
        var position = 0
        var line = 0
        var column = 0
        var indentation = 0
        var isIndenting = true
        var isFirst = true
    }
}
