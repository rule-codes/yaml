import YAML
import YAML_Org_YAML

extension Fixture {
    enum Error: Swift::Error, Equatable {
        case parse(YAML.Parse.Error)
        case compose(YAML.Compose.Error)
    }
}
