import XCTest
import UIKit
@testable import SharedKit
@testable import AIWidgetMaker

final class EngineV2ConformanceTests: XCTestCase {
    private func repoRootURL() -> URL {
        // AIWidgetMakerTests/EngineV2ConformanceTests.swift -> repo root
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    // MARK: - 1. Shared Fixtures (11 specs)

    func testAllElevenSharedFixturesDecodeAndRoundTrip() throws {
        let fixturesDir = repoRootURL().appendingPathComponent("shared/schema/fixtures")
        let files = try FileManager.default.contentsOfDirectory(at: fixturesDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        XCTAssertEqual(files.count, 11, "Expected 11 shared v2 fixtures")

        struct FixtureEnvelope: Decodable {
            var spec: WidgetSpec
            var expectedInitialState: WidgetState
        }

        for url in files {
            let data = try Data(contentsOf: url)
            let fixture = try JSONCoders.isoDecoder.decode(FixtureEnvelope.self, from: data)
            XCTAssertEqual(fixture.spec.format, 2, url.lastPathComponent)
            XCTAssertFalse(
                fixture.spec.layout.slots.allNodes.contains(where: { $0.node.hasUnknownNode }),
                "Unknown node in \(url.lastPathComponent)"
            )

            let computed = WidgetRuntime.initialState(for: fixture.spec, widgetId: fixture.spec.id)
            XCTAssertEqual(computed.values, fixture.expectedInitialState.values, "Initial state mismatch for \(url.lastPathComponent)")
            XCTAssertEqual(computed.undo.count, fixture.expectedInitialState.undo.count, "Undo mismatch for \(url.lastPathComponent)")

            // Encode -> Decode round-trip (verifies stack slots, null date initial, #RRGGBB hex)
            let encoded = try JSONCoders.isoEncoder.encode(fixture.spec)
            let redecoded = try JSONCoders.isoDecoder.decode(WidgetSpec.self, from: encoded)
            XCTAssertEqual(redecoded, fixture.spec, "Round-trip mismatch for \(url.lastPathComponent)")

            // Ensure null date decl encodes explicit `"initial": null`
            if let top = try JSONSerialization.jsonObject(with: encoded) as? [String: Any],
               let stateArr = top["state"] as? [[String: Any]] {
                for decl in stateArr where (decl["type"] as? String) == "date" {
                    XCTAssertTrue(decl.keys.contains("initial"), "Date state decl must always contain 'initial' key in \(url.lastPathComponent)")
                }
            }
        }
    }

    // MARK: - 2. Expression Conformance Vectors (34)

    func testExpressionConformanceVectors() throws {
        struct Vector: Decodable {
            struct Input: Decodable {
                var now: String
                var state: [WidgetStateDecl]
                var derived: [WidgetDerivedDecl]
            }
            var name: String
            var input: Input
            var expected: [String: StateValue]
        }

        let url = repoRootURL().appendingPathComponent("shared/schema/conformance/expressions.json")
        let vectors = try JSONDecoder().decode([Vector].self, from: Data(contentsOf: url))
        XCTAssertEqual(vectors.count, 34)

        for v in vectors {
            let now = try XCTUnwrap(WidgetRuntime.parseISODate(v.input.now), "Invalid now date in \(v.name)")
            let spec = WidgetSpec(
                id: "w-vec",
                title: v.name,
                family: .medium,
                style: WidgetStyle(),
                state: v.input.state,
                derived: v.input.derived,
                layout: WidgetLayout(shell: .stack, slots: WidgetLayoutSlots(primary: .spacer))
            )
            let initial = WidgetRuntime.initialState(for: spec, widgetId: "w-vec")
            let actual = WidgetRuntime.evaluateDerived(spec: spec, values: initial.values, now: now)
            XCTAssertEqual(actual, v.expected, "Expression vector failed: \(v.name)")
        }
    }

    // MARK: - 3. Placeholder Conformance Vectors (17)

    func testPlaceholderConformanceVectors() throws {
        struct Vector: Decodable {
            struct Input: Decodable {
                var template: String
                var values: [String: StateValue]
                var derived: [String: StateValue]
                var stateTypes: [String: String]?
            }
            var name: String
            var input: Input
            var expected: String
        }

        let url = repoRootURL().appendingPathComponent("shared/schema/conformance/placeholders.json")
        let vectors = try JSONDecoder().decode([Vector].self, from: Data(contentsOf: url))
        XCTAssertEqual(vectors.count, 17)

        for v in vectors {
            let actual = WidgetRuntime.interpolate(
                v.input.template,
                values: v.input.values,
                derived: v.input.derived,
                stateTypes: v.input.stateTypes ?? [:]
            )
            XCTAssertEqual(actual, v.expected, "Placeholder vector failed: \(v.name)")
        }
    }

    // MARK: - 4. Action Conformance Vectors (18)

    func testActionConformanceVectors() throws {
        struct Vector: Decodable {
            struct Input: Decodable {
                var state: [WidgetStateDecl]
                var actions: [WidgetAction]
            }
            struct Expected: Decodable {
                var values: [String: StateValue]
                var undoLength: Int
            }
            var name: String
            var input: Input
            var expected: Expected
        }

        let url = repoRootURL().appendingPathComponent("shared/schema/conformance/actions.json")
        let vectors = try JSONDecoder().decode([Vector].self, from: Data(contentsOf: url))
        XCTAssertEqual(vectors.count, 18)

        for v in vectors {
            let spec = WidgetSpec(
                id: "w-act",
                title: v.name,
                family: .medium,
                style: WidgetStyle(),
                state: v.input.state,
                layout: WidgetLayout(shell: .stack, slots: WidgetLayoutSlots(primary: .spacer))
            )
            var state = WidgetRuntime.initialState(for: spec, widgetId: "w-act")
            for action in v.input.actions {
                state = WidgetRuntime.applyAction(spec: spec, state: state, action: action)
            }
            XCTAssertEqual(state.values, v.expected.values, "Action vector values failed: \(v.name)")
            XCTAssertEqual(state.undo.count, v.expected.undoLength, "Action vector undoLength failed: \(v.name)")
        }
    }

    // MARK: - 5. All 142 Bundled v2 Templates Decode & Interpolate Cleanly

    func testAll142BundledTemplatesDecodeAndInterpolate() {
        let templates = SeedTemplates.bundledV2Templates()
        XCTAssertEqual(templates.count, 142, "Expected 142 bundled v2 templates")

        for tpl in templates {
            XCTAssertEqual(tpl.spec.format, 2, tpl.id)
            XCTAssertFalse(
                tpl.spec.layout.slots.allNodes.contains(where: { $0.node.hasUnknownNode }),
                "Unknown node in template \(tpl.id)"
            )
            let derived = WidgetRuntime.evaluateDerived(spec: tpl.spec, values: tpl.initialState.values)
            let types = tpl.spec.stateTypesMap

            func walk(_ node: WidgetNode) {
                switch node.kind {
                case .text(let content, _, _, _, _):
                    let out = WidgetRuntime.interpolate(content, values: tpl.initialState.values, derived: derived, stateTypes: types)
                    XCTAssertFalse(out.contains("{"), "Unresolved placeholder '\(out)' in template \(tpl.id)")
                case .badge(let label, _):
                    let out = WidgetRuntime.interpolate(label, values: tpl.initialState.values, derived: derived, stateTypes: types)
                    XCTAssertFalse(out.contains("{"), "Unresolved badge '\(out)' in template \(tpl.id)")
                default:
                    break
                }
                for child in node.children { walk(child) }
            }
            for slot in tpl.spec.layout.slots.allNodes { walk(slot.node) }
        }
    }

    // MARK: - 6. Icon & Font Registries

    func testIconAndFontRegistriesComplete() {
        XCTAssertEqual(IconRegistry.allNames.count, 276)
        XCTAssertEqual(FontRegistry.entries.count, 11)
        for token in FontToken.allCases {
            XCTAssertNotNil(FontRegistry.entry(for: token), "Missing font entry for \(token.rawValue)")
        }
        var missingSF: [String] = []
        for (name, entry) in IconRegistry.entries {
            if UIImage(systemName: entry.sf) == nil {
                missingSF.append("\(name)->\(entry.sf)")
            }
        }
        XCTAssertTrue(missingSF.isEmpty, "Missing SF Symbols on iOS: \(missingSF.sorted().joined(separator: ", "))")
    }

    // MARK: - 7. Unknown Node Forward-Compatibility

    func testUnknownNodeDecodesGracefullyWithoutCrashing() throws {
        let json = Data(#"{"type":"futureHologramChart","data":"xyz"}"#.utf8)
        let node = try JSONDecoder().decode(WidgetNode.self, from: json)
        XCTAssertEqual(node.kind, .unknown(type: "futureHologramChart"))
        XCTAssertTrue(node.hasUnknownNode)
    }

    // MARK: - 8. ProviderRelay Security Rules

    func testProviderRelaySecurityAndHeaderInjection() throws {
        let validOAI = ProviderRelayRequest(
            provider: "openai",
            path: "/v1/chat/completions",
            headers: [
                "authorization": "Bearer EVIL_SERVER_TOKEN",
                "cookie": "session=steal",
                "x-api-key": "evil",
                "content-type": "application/json",
            ],
            body: ["model": .string("gpt-5.4")]
        )
        let req = try ProviderRelay.buildURLRequest(for: validOAI, expectedProvider: .openai, apiKey: "sk-test-123")
        XCTAssertEqual(req.url?.absoluteString, "https://api.openai.com/v1/chat/completions")
        XCTAssertEqual(req.httpMethod, "POST")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test-123")
        XCTAssertNil(req.value(forHTTPHeaderField: "Cookie"))
        XCTAssertNil(req.value(forHTTPHeaderField: "x-api-key"))

        // Anthropic header injection
        let validAnt = ProviderRelayRequest(provider: "anthropic", path: "/v1/messages", body: [:])
        let antReq = try ProviderRelay.buildURLRequest(for: validAnt, expectedProvider: .anthropic, apiKey: "sk-ant-abc")
        XCTAssertEqual(antReq.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(antReq.value(forHTTPHeaderField: "x-api-key"), "sk-ant-abc")
        XCTAssertEqual(antReq.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")

        // Gemini header injection
        let validGem = ProviderRelayRequest(provider: "gemini", path: "/v1beta/models/gemini-3.8-flash:generateContent", body: [:])
        let gemReq = try ProviderRelay.buildURLRequest(for: validGem, expectedProvider: .gemini, apiKey: "AIza-test")
        XCTAssertEqual(gemReq.url?.absoluteString, "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent")
        XCTAssertEqual(gemReq.value(forHTTPHeaderField: "x-goog-api-key"), "AIza-test")

        // Custom /v1 deduplication
        let custom = ProviderRelayRequest(provider: "custom", path: "/v1/chat/completions", body: [:])
        let customReq = try ProviderRelay.buildURLRequest(
            for: custom,
            expectedProvider: .custom,
            apiKey: "or-key",
            customEndpoint: "https://openrouter.ai/api/v1"
        )
        XCTAssertEqual(customReq.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")

        // Reject provider mismatch
        XCTAssertThrowsError(try ProviderRelay.validateAndBuildURL(for: validAnt, expectedProvider: .openai))

        // Reject non-allowlisted paths & traversal
        for badPath in ["/v1/files", "/v1/chat/completions/../files", "/v1/chat/completions?redirect=evil", "https://evil.com/v1/chat/completions"] {
            let bad = ProviderRelayRequest(provider: "openai", path: badPath, body: [:])
            XCTAssertThrowsError(try ProviderRelay.validateAndBuildURL(for: bad, expectedProvider: .openai), "Should reject path: \(badPath)")
        }

        // Custom hex normalization
        let palette = CustomPalette(bg: "0f172a", bgEnd: "#1e293b", bgStops: ["0f172a", "#312e81"], bgAngle: 135, ink: "fff000", accent: "ff7a59")
        XCTAssertEqual(palette.bg, "#0F172A")
        XCTAssertEqual(palette.bgEnd, "#1E293B")
        XCTAssertEqual(palette.bgStops, ["#0F172A", "#312E81"])
        XCTAssertEqual(palette.accent, "#FF7A59")
        XCTAssertEqual(palette.ink, "#FFF000")
    }

    func testGenericVisualsAndActionsRuntime() throws {
        // Hex ColorToken round-trip
        let hexTok = try JSONCoders.decoder.decode(ColorToken.self, from: Data("\"#FF7A59\"".utf8))
        XCTAssertEqual(hexTok, .hex("#FF7A59"))

        // Direct SF Symbol prefix
        XCTAssertEqual(IconRegistry.sfSymbol(for: "sf:figure.run"), "figure.run")

        // SVGPathParser produces non-empty path
        let svgPath = SVGPathParser.parse("M0 90 L0 58 Q85 20 170 46 T338 30 L338 90 Z")
        XCTAssertFalse(svgPath.isEmpty)

        // abs, plural, local daysUntil, reset, set(number/flag), pushSeries, batch & atomic undo
        let spec = WidgetSpec(
            id: "w-wave-test",
            title: "Wave Test",
            family: .medium,
            style: WidgetStyle(theme: .obsidian, accent: .hex("#FF7A59")),
            state: [
                .number(key: "streak", initial: 2, min: 0, max: 30),
                .flag(key: "doneToday", initial: false),
                .series(key: "hist", initial: [1, 2]),
                .date(key: "target", initial: "2027-02-05"),
            ],
            derived: [
                WidgetDerivedDecl(key: "days", expr: .op(.daysUntil, [.ref("target")])),
                WidgetDerivedDecl(key: "absDays", expr: .op(.abs, [.number(-7)])),
                WidgetDerivedDecl(key: "oneWord", expr: .op(.plural, [.number(1), .string("day"), .string("days")])),
                WidgetDerivedDecl(key: "manyWord", expr: .op(.plural, [.number(5), .string("day"), .string("days")])),
                WidgetDerivedDecl(key: "zeroWord", expr: .op(.plural, [.number(0), .string("day"), .string("days"), .string("today")])),
            ],
            layout: WidgetLayout(shell: .heroMetric, slots: WidgetLayoutSlots(primary: .text("{streak}", style: .metric)))
        )
        XCTAssertTrue(spec.needsMidnightRollover)

        var st = WidgetRuntime.initialState(for: spec)
        let cal = Calendar.current
        let refDate = cal.date(from: DateComponents(year: 2027, month: 2, day: 1, hour: 12))!
        let derived = WidgetRuntime.evaluateDerived(spec: spec, values: st.values, now: refDate)
        XCTAssertEqual(derived["days"], .number(4))
        XCTAssertEqual(derived["absDays"], .number(7))
        XCTAssertEqual(derived["oneWord"], .text("day"))
        XCTAssertEqual(derived["manyWord"], .text("days"))
        XCTAssertEqual(derived["zeroWord"], .text("today"))

        // Batch mutates 3 keys in 1 atomic undo step
        st = WidgetRuntime.applyAction(spec: spec, state: st, action: .batch(actions: [
            .increment(key: "streak", step: 1),
            .set(key: "doneToday", value: .bool(true)),
            .pushSeries(key: "hist", value: .key("streak"), maxLength: 3),
        ]))
        XCTAssertEqual(st.values["streak"], .number(3))
        XCTAssertEqual(st.values["doneToday"], .flag(true))
        XCTAssertEqual(st.values["hist"], .series([1, 2, 3]))
        XCTAssertEqual(st.undo.count, 1)

        // Single undo reverts all 3 keys
        st = WidgetRuntime.applyAction(spec: spec, state: st, action: .undo)
        XCTAssertEqual(st.values["streak"], .number(2))
        XCTAssertEqual(st.values["doneToday"], .flag(false))
        XCTAssertEqual(st.values["hist"], .series([1, 2]))
        XCTAssertEqual(st.undo.count, 0)

        // Reset restores modified values to initial
        st = WidgetRuntime.applyAction(spec: spec, state: st, action: .set(key: "streak", value: .number(10)))
        XCTAssertEqual(st.values["streak"], .number(10))
        st = WidgetRuntime.applyAction(spec: spec, state: st, action: .reset(keys: nil))
        XCTAssertEqual(st.values["streak"], .number(2))
        st = WidgetRuntime.applyAction(spec: spec, state: st, action: .undo)
        XCTAssertEqual(st.values["streak"], .number(10))
    }
}
