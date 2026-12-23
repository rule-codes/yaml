internal import YAML

extension YAML.Encoder.Node {
    internal enum State {
        case empty
        case scalar(YAML.Encoder.Scalar)
        case sequence(Elements)
        case mapping(Members)
    }
}
