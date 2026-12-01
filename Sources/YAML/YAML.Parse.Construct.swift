public import YAML_Standard

extension YAML.Parse {
    /// A construct of YAML 1.2.2 that `YAML.Parse` recognises and refuses.
    @frozen
    public enum Construct: Sendable, Equatable {
        /// A `%YAML` or `%TAG` directive (section 6.8).
        case directive
        /// A node tag such as `!!str` or `!local` (section 6.9.1).
        case tag
        /// A complex mapping key introduced by `?` (sections 7.4.2 and 8.2.2).
        case key
        /// A second document in the stream (section 9.2).
        case document
    }
}
