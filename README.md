# yaml

Use this package to turn YAML text or UTF-8 bytes into a node graph without Foundation. Start from `YAML.Parse.events` to get the event stream, then pass it to `YAML.Compose.graph(from:schema:limits:)` to get the graph. It reads a YAML 1.2.2 document in block or flow style, and refuses what it does not read instead of guessing.

## Laws

- Parsing assigns no types. Plain scalars leave `YAML.Parse` untagged, and `YAML.Compose` types them by `YAML.Compose.Schema`. Quoted and block scalars are always strings.
- Under `.core` and `.json`, a plain scalar becomes null, boolean, integer or floating when it is spelled as that schema specifies. `on` and `yes` stay strings. Under `.failsafe` every scalar is a string.
- A missing value (`key:`, a bare `-`, an empty key) is an empty plain scalar: null under `.core`, the empty string under `.json` and `.failsafe`.
- An alias refers to the node its anchor named, not a copy, so a graph can contain cycles. An alias to an unknown anchor, or a repeated anchor, throws.
- Block mappings and sequences nest by indentation, in each other and around flow collections. A sequence that is a mapping value may sit at its key's indentation. An entry indented between two levels throws `invalidIndentation`.
- Indentation is spaces. A tab that separates tokens is read; a tab before a block sequence entry or a mapping key throws `tabIndentation`.
- A plain scalar runs over spaces, over `:` not followed by white space and over `#` not preceded by it, and folds over more indented lines. A comment starts at a `#` that begins a line or follows white space. Double-quoted scalars read every escape of YAML 1.2.2 section 5.7.
- Block scalars `|` and `>` take the chomping indicators `-` and `+` and an indentation indicator. The end of input is not a line break: a last line without one gets no line feed from clipping or keeping.
- Input that holds no node, empty or only comments, is `streamStart` then `streamEnd` with no document between them, and `YAML.Compose` throws `empty` for it.
- One document is read, with or without the `---` and `...` markers. `---` alone is a document whose root is an empty scalar.
- A second document, a tag, a `%` directive and a `?` key throw `unsupported` with the construct and its position.
- `YAML.Limits` bounds input bytes, events, depth, scalar length, node count and alias count. Exceeding one throws, so untrusted input is bounded by default.
