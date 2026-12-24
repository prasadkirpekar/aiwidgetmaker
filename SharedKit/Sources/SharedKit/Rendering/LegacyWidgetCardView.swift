import SwiftUI
import WidgetKit

// Crash-safe card shown when a legacy format-1 widget exists on disk.
public struct LegacyWidgetCardView: View {
    public var title: String
    public var family: WidgetFamilySize
    public var onRebuild: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    public init(title: String, family: WidgetFamilySize = .medium, onRebuild: (() -> Void)? = nil) {
        self.title = title
        self.family = family
        self.onRebuild = onRebuild
    }

    public var body: some View {
        let content = VStack(alignment: .leading, spacing: family == .small ? 6 : 10) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: family == .small ? 13 : 14, weight: .bold))
                    .foregroundStyle(Color(hex: 0x2563EB))
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(hex: 0x2563EB).opacity(0.14)))
                Text("UPDATE NEEDED")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Color(hex: 0x2563EB))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            Text(title)
                .font(.system(size: family == .small ? 15 : 18, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(family == .small ? 2 : 1)
            Text("Made with an older version — tap to rebuild")
                .font(.system(size: family == .small ? 11.5 : 13, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(family == .small ? 14 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(colorScheme == .dark ? Color(hex: 0x1C1F26) : Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color(hex: 0x2563EB).opacity(0.28), style: StrokeStyle(lineWidth: 1.2, dash: [6, 4]))
        )

        if let onRebuild {
            Button(action: onRebuild) { content }
                .buttonStyle(.plain)
        } else {
            content
        }
    }
}
