import Foundation

// MARK: - JSON Sample Compaction & Schema Discovery

public enum JSONSampleCompactor {
    private static let sensitiveKeyFragments = ["token", "secret", "password", "authorization", "api_key", "apikey", "cookie"]

    /// Scrubs secret-looking fields, trims arrays/long strings to keep prompts fast
    /// (~2.4 KB max), and extracts human-readable JSONPath + type/value hints for the LLM.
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
                        let kind = (val is NSNumber && CFGetTypeID(val as CFTypeRef) != CFBooleanGetTypeID()) ? "numberArray" : "stringArray"
                        out.append("\(prefix)[*].\(key) (\(kind))")
                    }
                    collectPaths(val as Any, prefix: "\(prefix)[0].\(key)", into: &out, limit: limit)
                }
            } else if let first = arr.first {
                let kind = (first is NSNumber && CFGetTypeID(first as CFTypeRef) != CFBooleanGetTypeID()) ? "numberArray" : "stringArray"
                out.append("\(prefix)[*] (\(kind))")
            }
            return
        }
        if let num = value as? NSNumber {
            if CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID() {
                out.append("\(prefix) (bool: \(num.boolValue))")
            } else {
                out.append("\(prefix) (number: \(num))")
            }
            return
        }
        if let s = value as? String {
            let preview = s.count > 36 ? String(s.prefix(36)) + "…" : s
            out.append("\(prefix) (string: \"\(preview)\")")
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

    /// Evaluates `fieldMap` (snapshot bindKey -> JSONPath) against `jsonData`
    /// (unwrapping MCP `result.content[0].text` JSON when present) and returns true
    /// if at least one key was updated.
    @discardableResult
    public static func apply(fieldMap: [String: String], jsonData: Data, to snapshot: inout WidgetSnapshot) -> Bool {
        guard !fieldMap.isEmpty,
              let root = unwrapPayload(data: jsonData) else { return false }
        var updated = false
        for (bindKey, path) in fieldMap {
            let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !bindKey.isEmpty, !trimmedPath.isEmpty else { continue }
            guard let resolved = evaluate(path: trimmedPath, root: root) else { continue }
            if let arr = resolved as? [Any] {
                let nums = arr.compactMap(asNumber)
                let strs = arr.compactMap(asDisplayString)
                if nums.count == arr.count && !nums.isEmpty {
                    snapshot.numberArrays[bindKey] = nums
                    updated = true
                } else if !strs.isEmpty {
                    snapshot.stringArrays[bindKey] = Array(strs.prefix(12))
                    updated = true
                }
            } else if let n = asNumber(resolved) {
                snapshot.numbers[bindKey] = n
                snapshot.strings[bindKey] = WidgetSnapshot.formatNumber(n)
                updated = true
            } else if let s = asDisplayString(resolved) {
                snapshot.strings[bindKey] = s
                updated = true
            }
        }
        return updated
    }

    /// Unwraps MCP JSON-RPC envelope (`result.content[0].text` containing JSON string)
    /// when a direct JSONPath doesn't start with `$.result`.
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
            let projected = arr.compactMap { resolve(segments: tail, current: $0) }
            return projected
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
                if let close = path[nextIdx...].firstIndex(of: "]") {
                    let inner = path[nextIdx..<close].trimmingCharacters(in: .whitespacesAndNewlines)
                    if inner == "*" {
                        segments.append(.wildcard)
                    } else if let idx = Int(inner) {
                        segments.append(.index(idx))
                    } else {
                        let clean = inner.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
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
            return WidgetSnapshot.formatNumber(num.doubleValue)
        }
        return nil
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
            "rss.feedTitle (string: \"\(String(feed.feedTitle.prefix(30)))\")",
            "rss.latestTitle (string: \"\(String((feed.items.first?.title ?? "").prefix(36)))\")",
            "rss.latestDate (string)",
            "rss.latestLink (string)",
            "rss.latestImage (string)",
            "rss.titles (stringArray)",
            "rss.count (number: \(feed.items.count))",
        ]
        return (String(preview.prefix(1000)), schema)
    }

    public static func apply(_ feed: RSSFeedResult, fieldMap: [String: String]?, to snapshot: inout WidgetSnapshot) {
        let titles = feed.items.prefix(8).map(\.title)
        let latest = feed.items.first
        let latestImage = feed.items.first(where: { !$0.imageURL.isEmpty })?.imageURL
        let feedName = feed.feedTitle.isEmpty ? "RSS Feed" : feed.feedTitle

        snapshot.strings["feedTitle"] = feedName
        snapshot.strings["kicker"] = feedName
        if let latest {
            snapshot.strings["latestTitle"] = latest.title
            snapshot.strings["headline"] = latest.title
            if !latest.dateText.isEmpty { snapshot.strings["latestDate"] = latest.dateText }
            if !latest.link.isEmpty { snapshot.strings["latestLink"] = latest.link }
        }
        if let latestImage {
            snapshot.strings["latestImage"] = latestImage
        }
        if !titles.isEmpty {
            snapshot.stringArrays["items"] = Array(titles)
            snapshot.stringArrays["bullets"] = Array(titles)
        }
        snapshot.numbers["itemCount"] = Double(feed.items.count)

        if let fieldMap {
            for (bindKey, sourceKey) in fieldMap {
                switch sourceKey.trimmingCharacters(in: .whitespacesAndNewlines) {
                case "rss.feedTitle": snapshot.strings[bindKey] = feedName
                case "rss.latestTitle": snapshot.strings[bindKey] = latest?.title ?? ""
                case "rss.latestDate": snapshot.strings[bindKey] = latest?.dateText ?? ""
                case "rss.latestLink": snapshot.strings[bindKey] = latest?.link ?? ""
                case "rss.latestImage": snapshot.strings[bindKey] = latestImage ?? ""
                case "rss.titles": snapshot.stringArrays[bindKey] = Array(titles)
                case "rss.count":
                    snapshot.numbers[bindKey] = Double(feed.items.count)
                    snapshot.strings[bindKey] = "\(feed.items.count)"
                default: break
                }
            }
        }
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
