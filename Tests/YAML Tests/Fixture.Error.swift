import YAML
import YAML_Standard

extension Fixture {
    enum Error: Swift::Error, Equatable {
        case parse(YAML.Parse.Error)
        case compose(YAML.Compose.Error)
    }
}
