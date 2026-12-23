extension YAML.Parse.Implementation {
    struct Properties {
        var anchor: YAML.Serialization.Anchor?
        var tag: Tag?
    }
}

extension YAML.Parse.Implementation.Properties {
    var isEmpty: Bool { anchor == nil && tag == nil }

    func tag(kind: YAML.Tag, implicit: YAML.Tag = .nonSpecific) -> YAML.Tag {
        switch tag {
        case nil: implicit

        case .kind: kind

        case .named(let tag): tag
        }
    }

    func joined(_ other: Self) -> Self? {
        guard anchor == nil || other.anchor == nil, tag == nil || other.tag == nil else { return nil }
        return Self(anchor: anchor ?? other.anchor, tag: tag ?? other.tag)
    }
}
