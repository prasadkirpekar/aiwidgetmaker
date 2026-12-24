import XCTest
import SwiftUI
@testable import SharedKit
@testable import AIWidgetMaker

final class ThemeResolutionTests: XCTestCase {
    func testAppearanceResolves() {
        XCTAssertEqual(AppearanceMode.system.resolvedColorScheme(current: .dark), .dark)
        XCTAssertEqual(AppearanceMode.system.resolvedColorScheme(current: .light), .light)
        XCTAssertEqual(AppearanceMode.light.resolvedColorScheme(current: .dark), .light)
        XCTAssertEqual(AppearanceMode.dark.resolvedColorScheme(current: .light), .dark)
    }

    func testLockedWidgetColorsPreserveIdentity() {
        let cobaltLight = BrandSurface.colors(theme: .cobalt, dark: false, tinted: false)
        let cobaltDark = BrandSurface.colors(theme: .cobalt, dark: true, tinted: false)
        XCTAssertEqual(cobaltLight.background, BrandSurface.cobalt)
        XCTAssertEqual(cobaltDark.background, BrandSurface.cobaltDark)
        XCTAssertEqual(cobaltLight.ink, .white)
        XCTAssertEqual(cobaltDark.ink, .white)

        let limeLight = BrandSurface.colors(theme: .lime, dark: false, tinted: false)
        XCTAssertEqual(limeLight.background, BrandSurface.lime)
        XCTAssertEqual(limeLight.ink, BrandSurface.limeInk)
    }

    func testMultiColorTokensAdaptContrastForLightAndDarkCanvases() {
        XCTAssertTrue(BrandSurface.isLightCanvas(theme: .adaptive, dark: false))
        XCTAssertTrue(BrandSurface.isLightCanvas(theme: .cream, dark: false))
        XCTAssertFalse(BrandSurface.isLightCanvas(theme: .obsidian, dark: false))
        let lightCoral = BrandSurface.tokenColor(.coral, on: .cream, dark: false)
        let darkCoral = BrandSurface.tokenColor(.coral, on: .obsidian, dark: false)
        XCTAssertNotEqual(lightCoral, darkCoral)
    }

    func testDeclarativeWidgetViewPreservesMultiColorTokens() {
        let spec = WidgetSpec(
            id: "w-colors",
            title: "Rings",
            family: .medium,
            style: WidgetStyle(theme: .obsidian, accent: .mint),
            state: [],
            layout: WidgetLayout(shell: .stack, slots: WidgetLayoutSlots(primary: .spacer))
        )
        let view = DeclarativeWidgetView(spec: spec, state: WidgetState(widgetId: "w-colors"), surfaceMode: .dark)
        XCTAssertEqual(view.resolveColor(nil), view.colors.ink)
        XCTAssertEqual(view.resolveColor(.accent), BrandSurface.tokenColor(.mint, on: .obsidian, dark: true, accent: .mint))
        XCTAssertNotEqual(view.resolveColor(.coral), view.resolveColor(.accent))
    }

    func testThreeTierModelGrouping() {
        let oaiGroups = AIProviderConfig.groupedModelsByTier(AIProviderConfig.seedModels(for: .openai), provider: .openai)
        XCTAssertEqual(oaiGroups.recommended.map(\.id), ["gpt-5.4"])
        XCTAssertEqual(oaiGroups.balanced.map(\.id), ["gpt-5.4-mini"])
        XCTAssertEqual(oaiGroups.lightweight.map(\.id), ["gpt-4.1-mini"])
    }
}
