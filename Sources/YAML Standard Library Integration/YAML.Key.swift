internal import YAML

extension YAML {
    internal struct Key: CodingKey {
        internal let stringValue: String
        internal let intValue: Int?

        internal init(stringValue: String, intValue: Int?) {
            self.stringValue = stringValue
            self.intValue = intValue
        }

        internal init(stringValue: String) {
            self.init(stringValue: stringValue, intValue: nil)
        }

        internal init(intValue: Int) {
            self.init(stringValue: String(intValue), intValue: intValue)
        }

        internal init(index: Int) {
            self.init(stringValue: "Index \(index)", intValue: index)
        }
    }
}

extension YAML.Key {

    internal static var `super`: Self { .init(stringValue: "super") }
}
