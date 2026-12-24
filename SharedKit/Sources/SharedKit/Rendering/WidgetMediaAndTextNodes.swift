import SwiftUI
import UIKit

extension DeclarativeWidgetView {
    @ViewBuilder
    func imageNodeView(
        urlBindKey: String?,
        url: String?,
        width: Double?,
        height: Double?,
        cornerRadius: Double?,
        contentMode: ImageContentMode,
        circular: Bool,
        fallbackSymbol: String?
    ) -> some View {
        let raw = (urlBindKey.flatMap { snapshot.strings[$0] } ?? url ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = SnapshotInterpolator.resolve(raw, snapshot: snapshot)
        let cachedData = resolved.isEmpty ? nil : AppGroupStore.shared.loadImageData(forKey: WidgetMediaCache.imageCacheKey(urlString: resolved))
        let uiImg = cachedData.flatMap(UIImage.init(data:))
        let cr = CGFloat(cornerRadius ?? 12)

        Group {
            if let uiImg {
                let img = Image(uiImage: uiImg)
                    .resizable()
                    .aspectRatio(contentMode: contentMode == .fit ? .fit : .fill)
                if let w = width, let h = height {
                    img.frame(width: w, height: h).clipped()
                } else if let h = height {
                    img.frame(maxWidth: .infinity, minHeight: h, maxHeight: h).clipped()
                } else if let w = width {
                    img.frame(width: w).clipped()
                } else {
                    img.frame(maxWidth: .infinity, maxHeight: 140).clipped()
                }
            } else {
                ZStack {
                    colors.ink.opacity(0.10)
                    Image(systemName: fallbackSymbol ?? "photo")
                        .font(.system(size: min(26, CGFloat(height ?? 44) * 0.42), weight: .medium))
                        .foregroundStyle(colors.ink.opacity(0.55))
                }
                .frame(width: width.map { CGFloat($0) }, height: CGFloat(height ?? 64))
                .frame(maxWidth: width == nil ? .infinity : nil)
            }
        }
        .clipShape(circular ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: cr, style: .continuous)))
    }

    @ViewBuilder
    func mapSnapshotNodeView(
        latKey: String?,
        lonKey: String?,
        lat: Double?,
        lon: Double?,
        label: String?,
        width: Double?,
        height: Double?,
        cornerRadius: Double?
    ) -> some View {
        let resolvedLat = latKey.flatMap { snapshot.numbers[$0] } ?? lat
        let resolvedLon = lonKey.flatMap { snapshot.numbers[$0] } ?? lon
        let cr = CGFloat(cornerRadius ?? 12)
        let h = CGFloat(height ?? (family == .small ? 72 : 96))
        let uiImg: UIImage? = {
            guard let rLat = resolvedLat, let rLon = resolvedLon else { return nil }
            let primaryKey = WidgetMediaCache.mapCacheKey(latitude: rLat, longitude: rLon, dark: isDark)
            if let data = AppGroupStore.shared.loadImageData(forKey: primaryKey), let img = UIImage(data: data) {
                return img
            }
            let altKey = WidgetMediaCache.mapCacheKey(latitude: rLat, longitude: rLon, dark: !isDark)
            return AppGroupStore.shared.loadImageData(forKey: altKey).flatMap(UIImage.init(data:))
        }()

        ZStack(alignment: .bottomLeading) {
            if let uiImg {
                Image(uiImage: uiImg)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width.map { CGFloat($0) }, height: h)
                    .frame(maxWidth: width == nil ? .infinity : nil)
                    .clipped()
            } else {
                ZStack {
                    colors.ink.opacity(0.12)
                    VStack(spacing: 4) {
                        Image(systemName: "map.fill")
                            .font(widgetFont(size: 20, weight: .semibold))
                            .foregroundStyle(resolveColor(spec.accentColor, fallback: colors.ink.opacity(0.65)))
                        if let rLat = resolvedLat, let rLon = resolvedLon {
                            Text(String(format: "%.2f, %.2f", rLat, rLon))
                                .font(widgetFont(size: 11, weight: .medium))
                                .monospacedDigit()
                                .opacity(0.7)
                        }
                    }
                }
                .frame(width: width.map { CGFloat($0) }, height: h)
                .frame(maxWidth: width == nil ? .infinity : nil)
            }

            if let label, !label.isEmpty {
                let text = SnapshotInterpolator.resolve(label, snapshot: snapshot)
                Text(text)
                    .font(widgetFont(size: 11 * fontScale, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.58)))
                    .foregroundStyle(Color.white)
                    .padding(6)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cr, style: .continuous))
    }

    @ViewBuilder
    func applyContainerSurface<Content: View>(_ content: Content, surfaceColor: ColorToken?) -> some View {
        if let surfaceColor {
            content
                .padding(isShortHeight ? 9 : 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(resolveSurface(surfaceColor)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(resolveColor(surfaceColor).opacity(0.24), lineWidth: 0.9))
        } else {
            content
        }
    }

    func widgetFont(size: CGFloat, weight: Font.Weight) -> Font {
        let isBold = (weight == .bold || weight == .heavy || weight == .black || weight == .semibold)
        if let customName = spec.fontDesign?.customFontName(bold: isBold) {
            return .custom(customName, size: size)
        }
        return .system(size: size, weight: weight, design: resolvedFontDesign)
    }

    func textView(_ value: String, style: TextStyleToken, maxLines: Int?, color: ColorToken?) -> some View {
        let scale = (style == .headline || style == .metric) ? displayFontScale : fontScale
        let size = (family == .small && style == .kicker ? 10.5 : style.pointSize) * (family == .small && style == .kicker ? 1.0 : scale)
        let weight: Font.Weight = style == .metric ? .heavy : (style == .headline ? .bold : (style == .kicker ? .bold : .medium))
        let minFactor: CGFloat = {
            if family == .small { return style == .kicker ? 0.52 : 0.72 }
            if style == .headline || style == .metric { return spec.typographyScale == .large ? 0.78 : 0.72 }
            return spec.typographyScale == .large ? 0.75 : 1
        }()
        let resolvedLineLimit: Int? = {
            if family == .small {
                if style == .kicker || style == .metric { return 1 }
                if let maxLines, maxLines > 1 { return min(maxLines, 4) }
                return style == .headline ? 2 : 1
            }
            return maxLines ?? (style == .headline ? 2 : nil)
        }()
        let trackingVal: CGFloat = style == .kicker ? (family == .small ? 0.35 : 0.75) : (style == .metric ? -0.4 : 0)
        return Text(style == .kicker ? value.uppercased() : value)
            .font(widgetFont(size: size, weight: weight))
            .tracking(trackingVal)
            .monospacedDigit()
            .minimumScaleFactor(minFactor)
            .lineLimit(resolvedLineLimit)
            .layoutPriority(family == .small && style == .kicker ? 1 : 0)
            .foregroundStyle(resolveColor(color))
            .opacity(style == .caption && color == nil ? 0.76 : 1)
            .widgetAccentable(isTinted)
    }

    func badgeView(_ value: String, color: ColorToken) -> some View {
        let fg = resolveColor(color)
        let bg = resolveSurface(color)
        return Text(value)
            .font(widgetFont(size: family == .small ? 10 : 11, weight: .bold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, family == .small ? 6.5 : 8.5)
            .padding(.vertical, family == .small ? 2.5 : 3.5)
            .background(Capsule().fill(bg))
            .overlay(Capsule().stroke(fg.opacity(0.22), lineWidth: 0.7))
            .foregroundStyle(fg)
    }
}
