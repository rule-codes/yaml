extension YAML {
    public enum Present {}
}

extension YAML.Present {
    public static func text(
        from stream: YAML.Serialization.Stream,
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Present.Error) -> String {
        guard (1...9).contains(options.indentation) else {
            throw .invalidIndentation(options.indentation)
        }
        var implementation = Implementation(
            events: stream.events,
            limits: limits,
            indentation: Int(options.indentation),
            options: options
        )
        return try implementation.present()
    }
}
