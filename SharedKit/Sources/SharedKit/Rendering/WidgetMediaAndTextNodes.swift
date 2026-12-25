import SwiftUI
import UIKit

extension DeclarativeWidgetView {
    @ViewBuilder
    func imageNodeView(
        url: String,
        width: Double?,
        height: Double?,
        cornerRadius: Double?,
        fit: ImageContentMode,
        circular: Bool,
        fallbackIcon: String?
    ) -> some View {
        let resolved = resolveText(url).trimmingCharacters(in: .whitespacesAndNewlines)
        let cachedData = resolved.isEmpty ? nil : AppGroupStore.shared.loadImageData(forKey: WidgetMediaCache.imageCacheKey(urlString: resolved))
        let uiImg = cachedData.flatMap(UIImage.init(data:))
        let cr = CGFloat(cornerRadius ?? 12)
        let fallbackSF = fallbackIcon.map(IconRegistry.sfSymbol) ?? "photo"

        Group {
            if let uiImg {
                let img = Image(uiImage: uiImg)
                    .resizable()
                    .aspectRatio(contentMode: fit == .fit ? .fit : .fill)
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
                    Image(systemName: fallbackSF)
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
        lat: Double?,
        lon: Double?,
        label: String?,
        width: Double?,
        height: Double?,
        cornerRadius: Double?
    ) -> some View {
        let cr = CGFloat(cornerRadius ?? 12)
        let h = CGFloat(height ?? (family == .small ? 72 : 96))
        let uiImg: UIImage? = {
            guard let rLat = lat, let rLon = lon else { return nil }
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
                            .foregroundStyle(resolveColor(style.accent, fallback: colors.ink.opacity(0.65)))
                        if let rLat = lat, let rLon = lon {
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
                Text(resolveText(label))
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
    func applyContainerBox<Content: View>(
        _ content: Content,
        surfaceColor: ColorToken?,
        box: ContainerBoxStyle
    ) -> some View {
        let cr = CGFloat(box.cornerRadius ?? 12)
        let pad: CGFloat? = {
            if let p = box.padding { return CGFloat(p) }
            if surfaceColor != nil || box.background != nil { return isShortHeight ? 9 : 11 }
            return nil
        }()

        let styled = Group {
            if let pad {
                content.padding(pad)
            } else {
                content
            }
        }
        .frame(maxWidth: (surfaceColor != nil || box.background != nil) ? .infinity : nil, alignment: .leading)
        .background {
            if let bgToken = box.background {
                let alpha = box.backgroundOpacity ?? 1.0
                let c1 = resolveColor(bgToken).opacity(alpha)
                if let bgEnd = box.backgroundEnd {
                    let c2 = resolveColor(bgEnd).opacity(alpha)
                    RoundedRectangle(cornerRadius: cr, style: .continuous)
                        .fill(LinearGradient(colors: [c1, c2], startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    RoundedRectangle(cornerRadius: cr, style: .continuous)
                        .fill(c1)
                }
            } else if let surfaceColor {
                RoundedRectangle(cornerRadius: cr, style: .continuous)
                    .fill(resolveSurface(surfaceColor))
            }
        }
        .overlay {
            if let borderCol = box.borderColor {
                RoundedRectangle(cornerRadius: cr, style: .continuous)
                    .stroke(resolveColor(borderCol), lineWidth: CGFloat(box.borderWidth ?? 1.0))
            } else if let surfaceColor {
                RoundedRectangle(cornerRadius: cr, style: .continuous)
                    .stroke(resolveColor(surfaceColor).opacity(0.24), lineWidth: 0.9)
            }
        }
        .opacity(box.opacity ?? 1.0)
        .offset(x: CGFloat(box.offsetX ?? 0), y: CGFloat(box.offsetY ?? 0))

        if let action = box.action {
            actionContainer(action: action) {
                styled.contentShape(RoundedRectangle(cornerRadius: cr, style: .continuous))
            }
        } else {
            styled
        }
    }

    @ViewBuilder
    func shapeNodeView(
        kind: ShapeKindToken,
        width: Double?,
        height: Double?,
        cornerRadius: Double?,
        fill: ColorToken?,
        fillEnd: ColorToken?,
        gradientDirection: GradientDirectionToken?,
        stroke: ColorToken?,
        strokeWidth: Double?,
        opacity: Double?,
        offsetX: Double?,
        offsetY: Double?
    ) -> some View {
        let cr = CGFloat(cornerRadius ?? 10)
        let w = width.map { CGFloat($0) }
        let h = height.map { CGFloat($0) } ?? ((kind == .circle || kind == .ring) ? (w ?? 36) : 28)
        let shape: AnyShape = {
            switch kind {
            case .rect: return AnyShape(Rectangle())
            case .roundedRect: return AnyShape(RoundedRectangle(cornerRadius: cr, style: .continuous))
            case .circle, .ring: return AnyShape(Circle())
            case .capsule: return AnyShape(Capsule())
            case .ellipse: return AnyShape(Ellipse())
            }
        }()

        ZStack {
            if kind != .ring, let fill {
                let c1 = resolveColor(fill)
                if let fillEnd {
                    let c2 = resolveColor(fillEnd)
                    shapeFillGradient(shape: shape, c1: c1, c2: c2, direction: gradientDirection)
                } else {
                    shape.fill(c1)
                }
            }
            if let strokeToken = stroke ?? (kind == .ring ? (fill ?? .accent) : nil) {
                let sw = CGFloat(strokeWidth ?? (kind == .ring ? 3.0 : 1.5))
                shape.stroke(resolveColor(strokeToken), lineWidth: sw)
            }
        }
        .frame(width: w, height: h)
        .frame(maxWidth: w == nil ? .infinity : nil)
        .opacity(opacity ?? 1.0)
        .offset(x: CGFloat(offsetX ?? 0), y: CGFloat(offsetY ?? 0))
        .widgetAccentable(isTinted)
    }

    @ViewBuilder
    func pathNodeView(
        d: String,
        viewBox: [Double],
        width: Double?,
        height: Double?,
        fill: ColorToken?,
        fillEnd: ColorToken?,
        gradientDirection: GradientDirectionToken?,
        stroke: ColorToken?,
        strokeWidth: Double?,
        opacity: Double?,
        offsetX: Double?,
        offsetY: Double?
    ) -> some View {
        let vbW = CGFloat(viewBox.first ?? 100)
        let vbH = CGFloat(viewBox.count > 1 ? viewBox[1] : 100)
        let vectorShape = AnyShape(SVGVectorShape(d: d, viewBoxWidth: vbW, viewBoxHeight: vbH))
        let w = width.map { CGFloat($0) }
        let h = CGFloat(height ?? 48)

        ZStack {
            if let fill {
                let c1 = resolveColor(fill)
                if let fillEnd {
                    let c2 = resolveColor(fillEnd)
                    shapeFillGradient(shape: vectorShape, c1: c1, c2: c2, direction: gradientDirection)
                } else {
                    vectorShape.fill(c1)
                }
            }
            if let stroke {
                vectorShape.stroke(
                    resolveColor(stroke),
                    style: StrokeStyle(lineWidth: CGFloat(strokeWidth ?? 1.5), lineCap: .round, lineJoin: .round)
                )
            }
        }
        .frame(width: w, height: h)
        .frame(maxWidth: w == nil ? .infinity : nil)
        .opacity(opacity ?? 1.0)
        .offset(x: CGFloat(offsetX ?? 0), y: CGFloat(offsetY ?? 0))
        .widgetAccentable(isTinted)
    }

    @ViewBuilder
    private func shapeFillGradient(shape: AnyShape, c1: Color, c2: Color, direction: GradientDirectionToken?) -> some View {
        switch direction ?? .diagonal {
        case .vertical:
            shape.fill(LinearGradient(colors: [c1, c2], startPoint: .top, endPoint: .bottom))
        case .horizontal:
            shape.fill(LinearGradient(colors: [c1, c2], startPoint: .leading, endPoint: .trailing))
        case .diagonal:
            shape.fill(LinearGradient(colors: [c1, c2], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .radial:
            shape.fill(RadialGradient(colors: [c1, c2], center: .center, startRadius: 2, endRadius: 120))
        }
    }

    func widgetFont(size: CGFloat, weight: Font.Weight, fontOverride: FontToken? = nil) -> Font {
        (fontOverride ?? style.font ?? .system).swiftUIFont(size: size, weight: weight)
    }

    func swiftUIFontWeight(_ token: FontWeightToken) -> Font.Weight {
        switch token {
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        }
    }

    func textView(
        _ value: String,
        style textStyle: TextStyleToken,
        maxLines: Int?,
        color: ColorToken?,
        overrides: TextOverrides = TextOverrides()
    ) -> some View {
        let scale = (textStyle == .headline || textStyle == .metric) ? displayFontScale : fontScale
        let size: Double = {
            if let explicit = overrides.size { return explicit }
            return (family == .small && textStyle == .kicker ? 10.5 : textStyle.pointSize) * (family == .small && textStyle == .kicker ? 1.0 : scale)
        }()
        let weight: Font.Weight = {
            if let explicit = overrides.weight { return swiftUIFontWeight(explicit) }
            return textStyle == .metric ? .heavy : (textStyle == .headline ? .bold : (textStyle == .kicker ? .bold : .medium))
        }()
        let minFactor: CGFloat = {
            if family == .small { return textStyle == .kicker ? 0.52 : 0.72 }
            if textStyle == .headline || textStyle == .metric { return style.typeScale == .large ? 0.78 : 0.72 }
            return style.typeScale == .large ? 0.75 : 1
        }()
        let resolvedLineLimit: Int? = {
            if family == .small {
                if textStyle == .kicker || textStyle == .metric { return 1 }
                if let maxLines, maxLines > 1 { return min(maxLines, 4) }
                return textStyle == .headline ? 2 : 1
            }
            return maxLines ?? (textStyle == .headline ? 2 : nil)
        }()
        let trackingVal: CGFloat = textStyle == .kicker ? (family == .small ? 0.35 : 0.75) : (textStyle == .metric ? -0.4 : 0)
        let shouldUppercase = overrides.uppercase ?? (textStyle == .kicker)
        let textAlignment: TextAlignment = {
            switch overrides.align {
            case .center: return .center
            case .trailing: return .trailing
            default: return .leading
            }
        }()
        let baseOpacity = overrides.opacity ?? (textStyle == .caption && color == nil ? 0.76 : 1.0)
        return Text(shouldUppercase ? value.uppercased() : value)
            .font(widgetFont(size: size, weight: weight, fontOverride: overrides.font))
            .tracking(trackingVal)
            .monospacedDigit()
            .contentTransition(.numericText())
            .multilineTextAlignment(textAlignment)
            .minimumScaleFactor(minFactor)
            .lineLimit(resolvedLineLimit)
            .layoutPriority(family == .small && textStyle == .kicker ? 1 : 0)
            .foregroundStyle(resolveColor(color))
            .opacity(baseOpacity)
            .offset(x: CGFloat(overrides.offsetX ?? 0), y: CGFloat(overrides.offsetY ?? 0))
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
            .widgetAccentable(isTinted)
    }
}
