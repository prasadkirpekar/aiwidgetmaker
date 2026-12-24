import Foundation

// MARK: - JSON Sample Compaction & Schema Discovery

public enum JSONSampleCompactor {
    private static let sensitiveKeyFragments = ["token", "secret", "password", "authorization", "api_key", "apikey", "cookie"]

    public static func compactAndDescribe(data: Data) -> (sample: String, paths: [String])? {
        guard let raw = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        let compacted = compactValue(raw)
        var paths: [String] = []
        collectPaths(compacted, prefix: "$", into: &paths, limit: 24)

        let sampleString: String
        if let serialized = try? JSONSerialization.data(withJSONObject: compacted, options: [.sortedKeys]),
           let str = String(data: serialized, encoding: .utf8) {
            sampleString = str.count > 2400 ? String(str.prefix(2400)) + "…" : str
        } else {
            let fallback = String(data: data, encoding: .utf8) ?? ""
            sampleString = String(fallback.prefix(2400))
        }
        return (sampleString, paths)
    }

    private static func compactValue(_ value: Any, depth: Int = 0) -> Any {
        guard depth < 6 else { return "…" }
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for key in dict.keys.sorted().prefix(20) {
                let lower = key.lowercased()
                if sensitiveKeyFragments.contains(where: { lower.contains($0) }) {
                    out[key] = "***"
                } else if let child = dict[key] {
                    out[key] = compactValue(child, depth: depth + 1)
                }
            }
            return out
        }
        if let arr = value as? [Any] {
            return Array(arr.prefix(2)).map { compactValue($0, depth: depth + 1) }
        }
        if let str = value as? String {
            return str.count > 120 ? String(str.prefix(120)) + "…" : str
        }
        return value
    }

    private static func collectPaths(_ value: Any, prefix: String, into out: inout [String], limit: Int) {
        guard out.count < limit else { return }
        if let dict = value as? [String: Any] {
            for key in dict.keys.sorted() {
                guard out.count < limit else { return }
                collectPaths(dict[key] as Any, prefix: "\(prefix).\(key)", into: &out, limit: limit)
            }
            return
        }
        if let arr = value as? [Any] {
            guard !arr.isEmpty else { return }
            if let first = arr.first as? [String: Any] {
                for key in first.keys.sorted().prefix(6) {
                    guard out.count < limit else { return }
                    let val = first[key]
                    if val is NSNumber || val is String {
                        let kind = (val is NSNumber && CFGetTypeID(val as CFTypeRef) != CFBooleanGetTypeID()) ? "series" : "list"
                        out.append("\(prefix)[*].\(key) (\(kind))")
                    }
                    collectPaths(val as Any, prefix: "\(prefix)[0].\(key)", into: &out, limit: limit)
                }
            } else if let first = arr.first {
                let kind = (first is NSNumber && CFGetTypeID(first as CFTypeRef) != CFBooleanGetTypeID()) ? "series" : "list"
                out.append("\(prefix)[*] (\(kind))")
            }
            return
        }
        if let num = value as? NSNumber {
            if CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID() {
                out.append("\(prefix) (flag: \(num.boolValue))")
            } else {
                out.append("\(prefix) (number: \(num))")
            }
            return
        }
        if let s = value as? String {
            let preview = s.count > 36 ? String(s.prefix(36)) + "…" : s
            out.append("\(prefix) (text: \"\(preview)\")")
        }
    }
}

// MARK: - JSONPath Evaluator for REST & MCP Sources

public enum JSONPathExtractor {
    private enum Segment {
        case key(String)
        case index(Int)
        case wildcard
    }

    /// Evaluates a JSONPath or bare field name against `jsonData` and returns typed StateValues.
    public static func extractField(_ path: String, jsonData: Data) -> StateValue? {
        guard let root = unwrapPayload(data: jsonData) else { return nil }
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.hasPrefix("$") ? trimmed : "$." + trimmed
        guard let resolved = evaluate(path: normalized, root: root) else { return nil }
        return convertToStateValue(resolved)
    }

    public static func extractAllFields(jsonData: Data) -> [String: StateValue] {
        guard let root = unwrapPayload(data: jsonData) as? [String: Any] else { return [:] }
        var out: [String: StateValue] = [:]
        for (k, v) in root {
            if let sv = convertToStateValue(v) {
                out[k] = sv
            }
        }
        return out
    }

    private static func convertToStateValue(_ resolved: Any) -> StateValue? {
        if let arr = resolved as? [Any] {
            let nums = arr.compactMap(asNumber)
            if nums.count == arr.count && !nums.isEmpty {
                return .series(nums)
            }
            let strs = arr.compactMap(asDisplayString)
            if !strs.isEmpty {
                return .list(Array(strs.prefix(12)))
            }
            return nil
        }
        if let num = resolved as? NSNumber {
            if CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID() {
                return .flag(num.boolValue)
            }
            return .number(num.doubleValue)
        }
        if let s = resolved as? String {
            return .text(s)
        }
        return nil
    }

    public static func unwrapPayload(data: Data) -> Any? {
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return nil
        }
        if let dict = obj as? [String: Any],
           let result = dict["result"] as? [String: Any],
           let content = result["content"] as? [[String: Any]] {
            let joined = content.compactMap { $0["text"] as? String }.joined(separator: "\n")
            if let innerData = joined.data(using: .utf8),
               let innerObj = try? JSONSerialization.jsonObject(with: innerData, options: [.fragmentsAllowed]) {
                return innerObj
            }
            return ["text": joined, "result": result]
        }
        return obj
    }

    private static func evaluate(path: String, root: Any) -> Any? {
        let segments = parseSegments(path)
        guard !segments.isEmpty else { return nil }
        return resolve(segments: segments[...], current: root)
    }

    private static func resolve(segments: ArraySlice<Segment>, current: Any) -> Any? {
        guard let head = segments.first else { return current }
        let tail = segments.dropFirst()
        switch head {
        case .key(let key):
            if let dict = current as? [String: Any], let next = dict[key] {
                return resolve(segments: tail, current: next)
            }
            return nil
        case .index(let idx):
            if let arr = current as? [Any], arr.indices.contains(idx) {
                return resolve(segments: tail, current: arr[idx])
            }
            return nil
        case .wildcard:
            guard let arr = current as? [Any] else { return nil }
            return arr.compactMap { resolve(segments: tail, current: $0) }
        }
    }

    private static func parseSegments(_ rawPath: String) -> [Segment] {
        var path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.hasPrefix("$.") { path = String(path.dropFirst(2)) }
        else if path.hasPrefix("$") { path = String(path.dropFirst(1)) }

        var segments: [Segment] = []
        var buffer = ""
        var i = path.startIndex

        func flushBuffer() {
            if !buffer.isEmpty {
                segments.append(.key(buffer))
                buffer = ""
            }
        }

        while i < path.endIndex {
            let ch = path[i]
            if ch == "." {
                flushBuffer()
                i = path.index(after: i)
            } else if ch == "[" {
                flushBuffer()
                let nextIdx = path.index(after: i)
                var closeIdx: String.Index?
                var quote: Character?
                var scan = nextIdx
                while scan < path.endIndex {
                    let sc = path[scan]
                    if let q = quote {
                        if sc == "\\" {
                            scan = path.index(after: scan)
                            if scan < path.endIndex { scan = path.index(after: scan) }
                            continue
                        }
                        if sc == q { quote = nil }
                    } else if sc == "'" || sc == "\"" {
                        quote = sc
                    } else if sc == "]" {
                        closeIdx = scan
                        break
                    }
                    scan = path.index(after: scan)
                }
                if let close = closeIdx {
                    let inner = path[nextIdx..<close].trimmingCharacters(in: .whitespacesAndNewlines)
                    if inner == "*" {
                        segments.append(.wildcard)
                    } else if let idx = Int(inner) {
                        segments.append(.index(idx))
                    } else {
                        let clean = inner
                            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                            .replacingOccurrences(of: "\\'", with: "'")
                            .replacingOccurrences(of: "\\\"", with: "\"")
                        if !clean.isEmpty { segments.append(.key(clean)) }
                    }
                    i = path.index(after: close)
                } else {
                    break
                }
            } else {
                buffer.append(ch)
                i = path.index(after: i)
            }
        }
        flushBuffer()
        return segments
    }

    private static func asNumber(_ value: Any) -> Double? {
        if let num = value as? NSNumber {
            if CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID() { return nil }
            return num.doubleValue
        }
        if let str = value as? String, let d = Double(str.trimmingCharacters(in: .whitespaces)) {
            return d
        }
        return nil
    }

    private static func asDisplayString(_ value: Any) -> String? {
        if let s = value as? String { return s }
        if let num = value as? NSNumber {
            if CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID() {
                return num.boolValue ? "Yes" : "No"
            }
            return WidgetRuntime.formatRuntimeNumber(num.doubleValue)
        }
        return nil
    }
}

// MARK: - Local Deterministic Field & Write Inference ("Connect Any API")

public enum DataSourceFieldInferrer {
    private static let sensitiveKeyFragments = ["token", "secret", "password", "authorization", "api_key", "apikey", "consumerkey", "consumer_key", "cookie"]
    private static let maxSampleBytes = 8_000
    private static let maxFields = 16

    public static func inferLocally(
        kind: RemoteSourceKind,
        data: Data?,
        rssFeed: RSSFeedResult?,
        tools: [MCPToolDescriptor],
        readOnly: Bool
    ) -> (fields: [CustomSourceFieldMapping], writes: [SourceManifestWrite], compactSample: String) {
        if kind == .rss {
            let feed = rssFeed ?? data.flatMap { RSSFeedParser.parse(data: $0) }
            let previewTitle = feed?.feedTitle
            let fields: [CustomSourceFieldMapping] = [
                CustomSourceFieldMapping(name: "feedTitle", type: .text, path: "feedTitle", samplePreview: previewTitle),
                CustomSourceFieldMapping(name: "latestTitle", type: .text, path: "latestTitle", samplePreview: feed?.items.first?.title),
                CustomSourceFieldMapping(name: "latestDate", type: .text, path: "latestDate", samplePreview: feed?.items.first?.dateText),
                CustomSourceFieldMapping(name: "latestLink", type: .text, path: "latestLink", samplePreview: feed?.items.first?.link),
                CustomSourceFieldMapping(name: "latestImage", type: .text, path: "latestImage"),
                CustomSourceFieldMapping(name: "titles", type: .list, path: "titles"),
                CustomSourceFieldMapping(name: "count", type: .number, path: "count", samplePreview: feed.map { "\($0.items.count)" }),
            ]
            let sample = feed.map { RSSFeedParser.summarize($0).summary } ?? ""
            return (fields, [], truncateUTF8(sample, maxBytes: maxSampleBytes))
        }

        var fields: [CustomSourceFieldMapping] = []
        var writes: [SourceManifestWrite] = []
        var compactSample = ""

        let readTools = tools.filter { !$0.isWrite }
        let writeTools = tools.filter { $0.isWrite }
        let primaryTool = kind == .remoteMCP ? readTools.first?.name : nil

        if let data, let root = JSONPathExtractor.unwrapPayload(data: data) {
            let scrubbed = scrubAndCompact(root, depth: 0)
            if let serialized = try? JSONSerialization.data(withJSONObject: scrubbed, options: [.sortedKeys]),
               let str = String(data: serialized, encoding: .utf8) {
                compactSample = truncateUTF8(str, maxBytes: maxSampleBytes)
            }
            collectMappings(root, path: "$", lastKey: "", depth: 0, tool: primaryTool, into: &fields)
        }

        if kind == .remoteMCP && fields.isEmpty {
            for tool in readTools.prefix(maxFields) {
                let desc = tool.description ?? ""
                fields.append(CustomSourceFieldMapping(
                    name: CustomSourceFieldMapping.sanitizeKeyName(tool.name, fallbackIndex: fields.count + 1),
                    type: .text,
                    path: "$",
                    tool: tool.name,
                    samplePreview: desc.isEmpty ? nil : String(desc.prefix(48))
                ))
            }
        }

        if kind == .remoteMCP && !readOnly {
            writes = writeTools.prefix(8).map {
                let desc = $0.description ?? ""
                return SourceManifestWrite(
                    name: $0.name,
                    description: desc.isEmpty ? "Run \($0.name)" : String(desc.prefix(200))
                )
            }
        }

        return (CustomSourceFieldMapping.dedupe(fields), writes, compactSample)
    }

    public static func truncateUTF8(_ string: String, maxBytes: Int) -> String {
        let data = Data(string.utf8)
        if data.count <= maxBytes { return string }
        var end = maxBytes
        while end > 0, String(data: data.prefix(end), encoding: .utf8) == nil {
            end -= 1
        }
        return String(data: data.prefix(end), encoding: .utf8) ?? ""
    }

    private static func formatKeySegment(_ key: String) -> String {
        let isSimple = !key.isEmpty && key.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") } && (key.first?.isLetter == true || key.first == "_")
        if isSimple { return ".\(key)" }
        let escaped = key.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
        return "['\(escaped)']"
    }

    private static func collectMappings(
        _ value: Any,
        path: String,
        lastKey: String,
        depth: Int,
        tool: String?,
        into out: inout [CustomSourceFieldMapping]
    ) {
        guard out.count < maxFields, depth <= 5 else { return }

        if let dict = value as? [String: Any] {
            for key in dict.keys.sorted().prefix(20) {
                guard out.count < maxFields else { break }
                let lower = key.lowercased()
                if sensitiveKeyFragments.contains(where: { lower.contains($0) }) { continue }
                let childPath = path == "$" ? "$\(formatKeySegment(key))" : "\(path)\(formatKeySegment(key))"
                if let child = dict[key] {
                    collectMappings(child, path: childPath, lastKey: key, depth: depth + 1, tool: tool, into: &out)
                }
            }
            return
        }

        if let arr = value as? [Any] {
            guard let first = arr.first else { return }
            let nums = arr.compactMap { v -> Double? in
                if let n = v as? NSNumber, CFGetTypeID(n as CFTypeRef) != CFBooleanGetTypeID() { return n.doubleValue }
                return nil
            }
            if nums.count == arr.count && !nums.isEmpty {
                out.append(CustomSourceFieldMapping(
                    name: CustomSourceFieldMapping.sanitizeKeyName(lastKey.isEmpty ? "values" : lastKey, fallbackIndex: out.count + 1),
                    type: .series,
                    path: path,
                    tool: tool,
                    samplePreview: "[\(nums.prefix(3).map { WidgetRuntime.formatRuntimeNumber($0) }.joined(separator: ", "))]"
                ))
                return
            }
            let strs = arr.compactMap { $0 as? String }
            if strs.count == arr.count && !strs.isEmpty {
                out.append(CustomSourceFieldMapping(
                    name: CustomSourceFieldMapping.sanitizeKeyName(lastKey.isEmpty ? "items" : lastKey, fallbackIndex: out.count + 1),
                    type: .list,
                    path: path,
                    tool: tool,
                    samplePreview: "[\(strs.prefix(2).map { String($0.prefix(16)) }.joined(separator: ", "))]"
                ))
                return
            }
            if first is [String: Any] {
                collectMappings(first, path: "\(path)[0]", lastKey: lastKey, depth: depth + 1, tool: tool, into: &out)
            }
            return
        }

        if let num = value as? NSNumber {
            let isBool = CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID()
            out.append(CustomSourceFieldMapping(
                name: CustomSourceFieldMapping.sanitizeKeyName(lastKey.isEmpty ? (isBool ? "flag" : "value") : lastKey, fallbackIndex: out.count + 1),
                type: isBool ? .flag : .number,
                path: path,
                tool: tool,
                samplePreview: isBool ? (num.boolValue ? "true" : "false") : WidgetRuntime.formatRuntimeNumber(num.doubleValue)
            ))
            return
        }

        if let str = value as? String {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            let isISO = WidgetRuntime.parseISODate(trimmed) != nil && trimmed.count >= 10 && trimmed.contains("-")
            let preview = trimmed.count > 48 ? String(trimmed.prefix(48)) + "…" : trimmed
            out.append(CustomSourceFieldMapping(
                name: CustomSourceFieldMapping.sanitizeKeyName(lastKey.isEmpty ? "text" : lastKey, fallbackIndex: out.count + 1),
                type: isISO ? .date : .text,
                path: path,
                tool: tool,
                samplePreview: preview
            ))
        }
    }

    private static func scrubAndCompact(_ value: Any, depth: Int) -> Any {
        guard depth < 6 else { return "…" }
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for key in dict.keys.sorted().prefix(20) {
                let lower = key.lowercased()
                if sensitiveKeyFragments.contains(where: { lower.contains($0) }) {
                    out[key] = "***"
                } else if let child = dict[key] {
                    out[key] = scrubAndCompact(child, depth: depth + 1)
                }
            }
            return out
        }
        if let arr = value as? [Any] {
            return Array(arr.prefix(2)).map { scrubAndCompact($0, depth: depth + 1) }
        }
        if let str = value as? String {
            return str.count > 120 ? String(str.prefix(120)) + "…" : str
        }
        return value
    }
}

// MARK: - RSS / Atom XML Parser

public struct RSSItem: Equatable, Sendable {
    public var title: String
    public var link: String
    public var dateText: String
    public var imageURL: String

    public init(title: String, link: String = "", dateText: String = "", imageURL: String = "") {
        self.title = title
        self.link = link
        self.dateText = dateText
        self.imageURL = imageURL
    }
}

public struct RSSFeedResult: Equatable, Sendable {
    public var feedTitle: String
    public var items: [RSSItem]

    public init(feedTitle: String, items: [RSSItem]) {
        self.feedTitle = feedTitle
        self.items = items
    }
}

public enum RSSFeedParser {
    public static func parse(data: Data) -> RSSFeedResult? {
        let delegate = ParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = true
        parser.parse()
        let feedTitle = delegate.feedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !feedTitle.isEmpty || !delegate.items.isEmpty else { return nil }
        return RSSFeedResult(feedTitle: feedTitle, items: delegate.items)
    }

    public static func summarize(_ feed: RSSFeedResult) -> (summary: String, schema: [String]) {
        let titles = feed.items.prefix(3).map(\.title).joined(separator: " | ")
        let preview = "Feed: \(feed.feedTitle.isEmpty ? "RSS Feed" : feed.feedTitle) · \(feed.items.count) items · Latest: \(titles)"
        let schema = [
            "feedTitle (text)",
            "latestTitle (text)",
            "latestDate (text)",
            "latestLink (text)",
            "latestImage (text)",
            "titles (list)",
            "count (number)",
        ]
        return (String(preview.prefix(1000)), schema)
    }

    public static func asFields(_ feed: RSSFeedResult) -> [String: StateValue] {
        let titles = Array(feed.items.prefix(8).map(\.title))
        let latest = feed.items.first
        let latestImage = feed.items.first(where: { !$0.imageURL.isEmpty })?.imageURL
        let feedName = feed.feedTitle.isEmpty ? "RSS Feed" : feed.feedTitle
        var out: [String: StateValue] = [
            "feedTitle": .text(feedName),
            "kicker": .text(feedName),
            "titles": .list(titles),
            "items": .list(titles),
            "bullets": .list(titles),
            "count": .number(Double(feed.items.count)),
            "itemCount": .number(Double(feed.items.count)),
        ]
        if let latest {
            out["latestTitle"] = .text(latest.title)
            out["headline"] = .text(latest.title)
            if !latest.dateText.isEmpty { out["latestDate"] = .text(latest.dateText) }
            if !latest.link.isEmpty { out["latestLink"] = .text(latest.link) }
        }
        if let latestImage {
            out["latestImage"] = .text(latestImage)
        }
        return out
    }

    private final class ParserDelegate: NSObject, XMLParserDelegate {
        var feedTitle = ""
        var items: [RSSItem] = []

        private var inItem = false
        private var currentElement = ""
        private var currentTitle = ""
        private var currentLink = ""
        private var currentDate = ""
        private var currentImageURL = ""
        private var capturedFeedTitle = false

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            let local = elementName.lowercased()
            currentElement = local
            if local == "item" || local == "entry" {
                inItem = true
                currentTitle = ""
                currentLink = ""
                currentDate = ""
                currentImageURL = ""
            } else if inItem && local == "link", let href = attributeDict["href"], !href.isEmpty {
                currentLink = href
            } else if inItem && currentImageURL.isEmpty {
                let rawURL = attributeDict["url"] ?? attributeDict["href"] ?? ""
                let typeAttr = (attributeDict["type"] ?? "").lowercased()
                let mediumAttr = (attributeDict["medium"] ?? "").lowercased()
                let isImageTag =
                    local == "thumbnail" ||
                    local.hasSuffix(":thumbnail") ||
                    (local == "enclosure" && typeAttr.hasPrefix("image/")) ||
                    ((local == "content" || local.hasSuffix(":content")) && (mediumAttr == "image" || typeAttr.hasPrefix("image/") || rawURL.lowercased().hasSuffix(".jpg") || rawURL.lowercased().hasSuffix(".jpeg") || rawURL.lowercased().hasSuffix(".png") || rawURL.lowercased().hasSuffix(".webp"))) ||
                    local == "image" || local.hasSuffix(":image")
                if isImageTag, rawURL.lowercased().hasPrefix("https://") {
                    currentImageURL = rawURL
                }
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inItem {
                switch currentElement {
                case "title": currentTitle += string
                case "link": currentLink += string
                case "pubdate", "updated", "published", "date", "dc:date": currentDate += string
                default: break
                }
            } else if currentElement == "title" && !capturedFeedTitle {
                feedTitle += string
            }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let local = elementName.lowercased()
            if !inItem && local == "title" {
                capturedFeedTitle = true
            }
            if local == "item" || local == "entry" {
                inItem = false
                let t = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty && items.count < 15 {
                    items.append(RSSItem(
                        title: t,
                        link: currentLink.trimmingCharacters(in: .whitespacesAndNewlines),
                        dateText: currentDate.trimmingCharacters(in: .whitespacesAndNewlines),
                        imageURL: currentImageURL.trimmingCharacters(in: .whitespacesAndNewlines)
                    ))
                }
            }
            currentElement = ""
        }
    }
}
