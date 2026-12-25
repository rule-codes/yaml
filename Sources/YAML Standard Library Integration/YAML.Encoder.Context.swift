internal import YAML

extension YAML.Encoder {
    internal final class Context {
        internal let limits: YAML.Limits
        internal let userInfo: [CodingUserInfoKey: any Sendable]

        internal init(limits: YAML.Limits, userInfo: [CodingUserInfoKey: some Sendable]) {
            self.limits = limits
            self.userInfo = userInfo
        }
    }
}
