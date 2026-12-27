extension YAML.Present {
    struct Implementation {
        let events: [YAML.Serialization.Event]
        let limits: YAML.Limits
        let options: Options
        let indentation: Int
        var writer: Writer
        var position = 0
        var handles: [String: String] = [:]
        var anchors: Set<YAML.Serialization.Anchor> = []

        init(events: [YAML.Serialization.Event], limits: YAML.Limits, indentation: Int, options: Options) {
            self.events = events
            self.limits = limits
            self.options = options
            self.indentation = indentation
            writer = Writer(options)
        }
    }
}

extension YAML.Present.Implementation {
    mutating func present() throws(YAML.Present.Error) -> String {
        guard case .streamStart = try event() else { throw unexpected }
        step()
        var isClosed = true
        while case .documentStart(let explicit, let directives, _) = try event() {
            step()
            if !directives.isEmpty, !isClosed {
                writer.write("...")
                writer.breakLine()
                isClosed = true
            }
            try present(directives)
            let isBlank = try isBlank()
            if explicit || options.start == .always || !directives.isEmpty || !isClosed || isBlank {
                writer.indicate("---")
            }
            anchors.removeAll()
            try presentNode(.init(parent: -1, depth: 0, isInline: writer.column == 0))
            guard case .documentEnd(let explicit, _) = try event() else { throw unexpected }
            step()
            writer.startLine(at: 0)
            isClosed = explicit || options.end == .always
            if isClosed {
                writer.write("...")
                writer.breakLine()
            }
        }
        guard case .streamEnd = try event() else { throw unexpected }
        step()
        guard position == events.count else { throw unexpected }
        return String(writer.output)
    }

    func event(after count: Int = 0) throws(YAML.Present.Error) -> YAML.Serialization.Event {
        let index = position + count
        guard index >= 0, index < events.count else { throw .unexpectedEnd }
        return events[index]
    }

    mutating func step() { position += 1 }

    var unexpected: YAML.Present.Error { .unexpectedEvent(index: position) }

    private func isBlank() throws(YAML.Present.Error) -> Bool {
        guard case .scalar(let content, nil, .nonSpecific, .plain, _) = try event() else {
            return false
        }
        return content.isEmpty
    }
}
