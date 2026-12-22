import WidgetKit
import SwiftUI
import AppIntents
import SharedKit

@main
struct AIWidgetBundle {
    @MainActor
    static func main() {
        if #available(iOS 18.0, *) {
            ConfigurableAIWidgetPrompting.main()
        } else {
            ConfigurableAIWidget.main()
        }
    }
}

struct AIWidgetMakerWidgetsIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [SharedKitAppIntentsPackage.self] }
}

struct AIWidgetEntry: TimelineEntry {
    var date: Date
    var configuration: WidgetConfigEntity?
    var spec: WidgetSpec?
    var snapshot: WidgetSnapshot?
    var isPreview: Bool = false
}

struct AIWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    var entry: AIWidgetEntry

    var body: some View {
        if let spec = entry.spec, let snapshot = entry.snapshot {
            if isAccessory {
                accessoryView(spec: spec, snapshot: snapshot)
            } else {
                DeclarativeWidgetView(spec: spec, snapshot: snapshot, family: familySize, widgetKitMode: true, cornerRadius: 0)
                    .containerBackground(for: .widget) {
                        let dark = scheme == .dark
                        BrandSurface.backgroundGradient(theme: spec.surfaceTheme, gradientTo: spec.backgroundGradientTo, dark: dark, tinted: false)
                    }
            }
        } else {
            genericUnconfiguredView
        }
    }

    private var isAccessory: Bool {
        family == .accessoryCircular || family == .accessoryRectangular || family == .accessoryInline
    }

    private var familySize: WidgetFamilySize {
        switch family {
        case .systemSmall: return .small
        case .systemLarge, .systemExtraLarge: return .large
        default: return .medium
        }
    }

    @ViewBuilder
    private var genericUnconfiguredView: some View {
        switch family {
        case .accessoryInline:
            Label(entry.isPreview ? "AI Widget Maker" : "Tap to choose widget", systemImage: "sparkles")
                .containerBackground(for: .widget) { Color.clear }

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 2) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .bold))
                    Text(entry.isPreview ? "AI" : "Pick")
                        .font(.system(size: 11, weight: .bold))
                }
            }
            .containerBackground(for: .widget) { Color.clear }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.caption.bold())
                    Text("AI Widget Maker")
                        .font(.caption.bold())
                        .lineLimit(1)
                }
                Text(entry.isPreview ? "Choose any custom widget" : "Tap to choose widget")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }

        case .systemSmall:
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white.opacity(0.20)))
                Spacer(minLength: 4)
                Text("AI Widget Maker")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(entry.isPreview ? "Any custom widget" : "Hold → Edit Widget")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(for: .widget) { genericBrandGradient }

        case .systemMedium:
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.white.opacity(0.20)))
                        Text("AI Widget Maker")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    Text(entry.isPreview ? "Add to Home Screen to pick any widget you built" : "Select a Widget")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(entry.isPreview ? "Charts · Live APIs · Interactive" : "Touch & hold → Edit Widget")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(spacing: 8) {
                    miniShowcaseTile(icon: "chart.line.uptrend.xyaxis", label: "Charts")
                    miniShowcaseTile(icon: "hand.tap.fill", label: "Interactive")
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { genericBrandGradient }

        default:
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white.opacity(0.20)))
                    Text("AI Widget Maker")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                    Spacer()
                }
                Text(entry.isPreview ? "Choose any custom widget from your library when you add this widget." : "No widget selected yet.")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                HStack(spacing: 10) {
                    miniShowcaseTile(icon: "chart.line.uptrend.xyaxis", label: "Charts & Rings")
                    miniShowcaseTile(icon: "dot.radiowaves.up.forward", label: "APIs & RSS")
                    miniShowcaseTile(icon: "hand.tap.fill", label: "Tap Controls")
                }
                Spacer(minLength: 4)
                Text(entry.isPreview ? "Works on Home Screen & Lock Screen" : "Touch & hold → Edit Widget → Widget")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.86))
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(for: .widget) { genericBrandGradient }
        }
    }

    private var genericBrandGradient: LinearGradient {
        LinearGradient(
            colors: scheme == .dark
                ? [Color(hex: 0x0F172A), Color(hex: 0x1E1B4B)]
                : [Color(hex: 0x1D4ED8), Color(hex: 0x4338CA)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private func miniShowcaseTile(icon: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white.opacity(0.16)))
    }

    @ViewBuilder
    private func accessoryView(spec: WidgetSpec, snapshot rawSnapshot: WidgetSnapshot) -> some View {
        let snapshot = spec.resolvedSnapshot(from: rawSnapshot)
        let titleRaw = spec.accessorySummary.map { s in s.titleBindKey.flatMap { snapshot.strings[$0] } ?? s.title }
            ?? (snapshot.strings["headline"] ?? snapshot.strings["meetingTitle"] ?? spec.title)
        let subRaw = spec.accessorySummary.map { s in s.subtitleBindKey.flatMap { snapshot.strings[$0] } ?? s.subtitle }
            ?? (snapshot.strings["kicker"] ?? snapshot.strings["inMinutes"] ?? snapshot.strings["cupsLabel"] ?? spec.title)
        let title = SnapshotInterpolator.resolve(titleRaw, snapshot: snapshot)
        let subtitle = SnapshotInterpolator.resolve(subRaw, snapshot: snapshot)
        let symbol = spec.accessorySummary?.sfSymbol ?? "sparkles"

        switch family {
        case .accessoryInline:
            Label(title, systemImage: symbol)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    if !symbol.isEmpty {
                        Image(systemName: symbol).font(.system(size: 12, weight: .bold))
                    }
                    Text(title)
                        .font(.system(size: 11, weight: .bold))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
                .padding(4)
            }
            .containerBackground(for: .widget) { Color.clear }
        default:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if !symbol.isEmpty {
                        Image(systemName: symbol).font(.caption.bold())
                    }
                    Text(title).font(.caption.bold()).lineLimit(1)
                }
                if !subtitle.isEmpty {
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.secondary.opacity(0.25) }
        }
    }
}

// MARK: - Widget Canvas Previews (per-family, fixed entries)
private func previewEntry(_ id: String) -> AIWidgetEntry {
    let spec = SeedTemplates.canonical.first { $0.id == id }!
    return AIWidgetEntry(date: Date(),
                         configuration: WidgetConfigEntity(id: spec.id, title: spec.title),
                         spec: spec,
                         snapshot: SeedTemplates.canonicalSnapshot(for: spec))
}

private struct FixedEntryProvider: AppIntentTimelineProvider, TimelineProvider {
    var widgetId: String
    func placeholder(in context: Context) -> AIWidgetEntry { previewEntry(widgetId) }
    func snapshot(for configuration: WidgetConfigIntent, in context: Context) async -> AIWidgetEntry { previewEntry(widgetId) }
    func timeline(for configuration: WidgetConfigIntent, in context: Context) async -> Timeline<AIWidgetEntry> {
        Timeline(entries: [previewEntry(widgetId)], policy: .never)
    }
    func getSnapshot(in context: Context, completion: @escaping (AIWidgetEntry) -> Void) {
        completion(previewEntry(widgetId))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AIWidgetEntry>) -> Void) {
        completion(Timeline(entries: [previewEntry(widgetId)], policy: .never))
    }
}

#Preview("Generic Preview — Medium", as: .systemMedium, widget: { ConfigurableAIWidget() }) {
    FixedEntryProvider(widgetId: "w-meeting")
}
#Preview("Meeting — Medium", as: .systemMedium, widget: { ConfigurableAIWidget() }) {
    FixedEntryProvider(widgetId: "w-meeting")
}
#Preview("Launch — Large", as: .systemLarge, widget: { ConfigurableAIWidget() }) {
    FixedEntryProvider(widgetId: "w-launch")
}
#Preview("Pickleball — Small", as: .systemSmall, widget: { ConfigurableAIWidget() }) {
    FixedEntryProvider(widgetId: "w-pickleball")
}
#Preview("Water — Medium", as: .systemMedium, widget: { ConfigurableAIWidget() }) {
    FixedEntryProvider(widgetId: "w-water")
}
#Preview("Lock Screen", as: .accessoryRectangular, widget: { ConfigurableAIWidget() }) {
    FixedEntryProvider(widgetId: "w-meeting")
}
