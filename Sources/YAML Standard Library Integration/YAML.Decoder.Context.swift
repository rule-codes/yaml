internal import YAML

extension YAML.Decoder {
    internal final class Context {
        internal let schema: YAML.Compose.Schema
        internal let limits: YAML.Limits
        internal let userInfo: [CodingUserInfoKey: any Sendable]
        internal var visited: UInt = 0

        internal init(
            schema: YAML.Compose.Schema,
            limits: YAML.Limits,
            userInfo: [CodingUserInfoKey: some Sendable]
        ) {
            self.schema = schema
            self.limits = limits
            self.userInfo = userInfo
        }
    }
}
