import SwiftUI
import UIKit
import SharedKit

// Shared601 UI atoms matching htmlUI/styles.css (chips, segmented, grouped rows, badges).
struct SectionLabel: View {
    var text: String
    var body: some View {
        Text(text.uppercased()).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }
}

struct ChipButton: View {
    var title: String
    var isActive: Bool = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 14, weight: .medium))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(isActive ? Color(hex: 0x2563EB) : Color(uiColor: .secondarySystemGroupedBackground)))
                .overlay(Capsule().stroke(isActive ? Color.clear : Color.primary.opacity(0.08), lineWidth: 1))
                .foregroundStyle(isActive ? .white : Color.primary.opacity(0.72))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain).frame(minHeight: 40)
    }
}

struct PressableRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(configuration.isPressed ? Color.primary.opacity(0.08) : Color.clear)
            .contentShape(Rectangle())
    }
}

struct SegmentedControl<T: Hashable>: View {
    @Environment(\.colorScheme) private var colorScheme
    var options: [(value: T, label: String)]
    @Binding var selection: T
    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.value) { opt in
                let isSelected = selection == opt.value
                Button { selection = opt.value } label: {
                    Text(opt.label).font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isSelected ? (colorScheme == .dark ? Color(uiColor: .tertiarySystemBackground) : Color(uiColor: .systemBackground)) : .clear)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? (colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.06)) : .clear, lineWidth: 0.5))
                                .shadow(color: isSelected ? .black.opacity(colorScheme == .dark ? 0.35 : 0.08) : .clear, radius: 2, y: 1)
                        )
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 11).fill(Color.secondary.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
    }
}

extension View {
    /// Fades the trailing edge of a horizontal scroll strip into the grouped
    /// background so clipped chips read as "scrollable", not broken.
    func trailingFade(background: Color = Color(uiColor: .systemGroupedBackground)) -> some View {
        overlay(alignment: .trailing) {
            LinearGradient(
                colors: [background.opacity(0), background],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: 36)
            .allowsHitTesting(false)
        }
    }

    func readableContentWidth(_ maxWidth: CGFloat = 680) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}

struct PillBadge: View {
    var text: String
    var tone: String = "blue" // green | blue | amber | red | muted
    var body: some View {
        let (bg, fg): (Color, Color) = {
            switch tone {
            case "green": return (Color(hex: 0x16A34A).opacity(0.14), Color(hex: 0x16A34A))
            case "amber": return (Color(hex: 0xD97706).opacity(0.16), Color(hex: 0xD97706))
            case "red": return (Color(hex: 0xDC2626).opacity(0.14), Color(hex: 0xDC2626))
            case "muted": return (Color.secondary.opacity(0.14), .secondary)
            default: return (Color(hex: 0x2563EB).opacity(0.14), Color(hex: 0x2563EB))
            }
        }()
        Text(text).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(bg)).foregroundStyle(fg)
    }
}

private struct ScaledPreviewWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

/// Canonical iOS WidgetKit preview renderer: renders `DeclarativeWidgetView` at
/// its true family reference size (Small 170×170, Medium 360×170, Large 360×360)
/// and scales it proportionally to fit the container width and optional `maxHeight`.
struct ScaledWidgetPreview: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    var spec: WidgetSpec
    var state: WidgetState
    var surfaceMode: WidgetSurfaceMode = .default
    var family: WidgetFamilySize = .medium
    var maxHeight: CGFloat? = nil
    var cornerRadius: CGFloat = 22
    var onAction: ((WidgetAction) -> Void)? = nil

    @State private var measuredWidth: CGFloat = max(280, UIScreen.main.bounds.width - 40)

    var body: some View {
        let ref = family.referenceSize
        let availableWidth = max(120, measuredWidth)
        let maxScale: CGFloat = horizontalSizeClass == .regular ? 1.22 : (family == .small ? 1.0 : 1.15)
        let scaleW = min(maxScale, availableWidth / ref.width)
        let scaleH = maxHeight.map { $0 / ref.height } ?? .infinity
        let scale = max(0.35, min(scaleW, scaleH))
        let displayW = ref.width * scale
        let displayH = ref.height * scale

        HStack(spacing: 0) {
            Spacer(minLength: 0)
            DeclarativeWidgetView(
                spec: spec,
                state: state,
                surfaceMode: surfaceMode,
                family: family,
                fillHeight: true,
                cornerRadius: cornerRadius,
                onAction: onAction ?? { _ in }
            )
            .frame(width: ref.width, height: ref.height)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06), lineWidth: 1)
                    .allowsHitTesting(false)
            )
            .scaleEffect(scale, anchor: .center)
            .frame(width: displayW, height: displayH)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { geo in
                Color.clear
                    .preference(key: ScaledPreviewWidthKey.self, value: geo.size.width)
            }
            .allowsHitTesting(false)
        )
        .onPreferenceChange(ScaledPreviewWidthKey.self) { width in
            if width > 0, abs(width - measuredWidth) > 0.5 {
                measuredWidth = width
            }
        }
    }
}

struct WidgetCardView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    var widget: StudioWidget
    var size: WidgetFamilySize = .medium
    var surface: WidgetSurfaceMode = .default
    var showMeta: Bool = true
    var constrainToWidgetFrame: Bool = true
    var maxPreviewHeight: CGFloat? = nil
    var onTap: (() -> Void)?
    @State private var showRenameAlert = false
    @State private var renameDraft = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            widgetPreview
                .shadow(color: Color.black.opacity(0.07), radius: 8, y: 3)
                .contentShape(RoundedRectangle(cornerRadius: 22))
                .onTapGesture { onTap?() }
                .contextMenu {
                    Button {
                        renameDraft = widget.title
                        showRenameAlert = true
                    } label: {
                        Label("Rename", systemImage: "pencil")
                    }
                    Button { coordinator.activeSheet = .addToHome(widgetId: widget.id) } label: {
                        Label("Add to Home Screen", systemImage: "plus.square.on.square")
                    }
                    Button { coordinator.duplicateWidget(widget.id) } label: {
                        Label("Duplicate", systemImage: "doc.on.doc")
                    }
                    Button { coordinator.copyWidgetForExternalAI(widget.id) } label: {
                        Label("Edit with ChatGPT / Claude", systemImage: "sparkles")
                    }
                    Divider()
                    Button(role: .destructive) { coordinator.deleteWidget(widget.id) } label: {
                        Label("Delete Widget", systemImage: "trash")
                    }
                }
                .alert("Rename Widget", isPresented: $showRenameAlert) {
                    TextField("Widget name", text: $renameDraft)
                    Button("Save") {
                        let trimmed = renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        var s = widget.spec
                        s.title = String(trimmed.prefix(32))
                        coordinator.updateSpec(s, widgetId: widget.id)
                        coordinator.toastMessage("Widget renamed")
                    }
                    Button("Cancel", role: .cancel) {}
                }
            if showMeta {
                HStack {
                    Text("\(widget.title) · ").font(.system(size: 13)).foregroundStyle(.secondary)
                    + Text(widget.detectedOnHomeScreen ? "On Home Screen" : "Library only").font(.system(size: 13)).foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder
    private var widgetPreview: some View {
        if widget.isLegacyFormat1 {
            LegacyWidgetCardView(title: widget.title, family: size) {
                Task { await coordinator.rebuildLegacyWidget(widget.id) }
            }
            .frame(height: size == .large ? 220 : 158)
        } else if constrainToWidgetFrame || maxPreviewHeight != nil {
            ScaledWidgetPreview(
                spec: widget.spec,
                state: widget.state,
                surfaceMode: surface,
                family: size,
                maxHeight: maxPreviewHeight,
                cornerRadius: 22
            ) { action in
                coordinator.applyAction(widgetId: widget.id, action: action)
            }
        } else {
            let border = RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06), lineWidth: 1)
                .allowsHitTesting(false)
            DeclarativeWidgetView(
                spec: widget.spec,
                state: widget.state,
                surfaceMode: surface,
                family: size,
                fillHeight: false
            ) { action in
                coordinator.applyAction(widgetId: widget.id, action: action)
            }
            .frame(minHeight: size == .large ? 260 : 158, alignment: .topLeading)
            .overlay(border)
        }
    }
}

struct RootHeaderView: View {
    var title: String
    var trailing: AnyView?
    var body: some View {
        HStack(spacing: 6) {
            Button { } label: { Image(systemName: "line.3.horizontal").font(.system(size: 22, weight: .semibold)) }
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Open Menu")
            Text(title).font(.system(size: 18, weight: .bold))
            Spacer()
            if let trailing { trailing }
        }
        .padding(.horizontal, 10)
        .background(Color(uiColor: .systemBackground).opacity(0.88))
        .overlay(Divider(), alignment: .bottom)
    }
}

extension View {
    func groupedCard() -> some View {
        background(RoundedRectangle(cornerRadius: 16).fill(Color(uiColor: .secondarySystemBackground)))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.secondary.opacity(0.18), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    func dismissKeyboardOnTapOutside() -> some View {
        background(
            WindowKeyboardDismissInstaller()
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        )
    }
}

private struct WindowKeyboardDismissInstaller: UIViewRepresentable {
    func makeUIView(context: Context) -> KeyboardDismissAnchorView {
        KeyboardDismissAnchorView()
    }

    func updateUIView(_ uiView: KeyboardDismissAnchorView, context: Context) {}
}

private final class KeyboardDismissAnchorView: UIView, UIGestureRecognizerDelegate {
    private weak var installedWindow: UIWindow?
    private lazy var tapRecognizer: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        return tap
    }()

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if let installedWindow, installedWindow !== newWindow {
            installedWindow.removeGestureRecognizer(tapRecognizer)
            self.installedWindow = nil
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        if installedWindow !== window {
            window.addGestureRecognizer(tapRecognizer)
            installedWindow = window
        }
    }

    @objc private func handleTap() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var current = touch.view
        while let view = current {
            if view is UITextField || view is UITextView {
                return false
            }
            let className = NSStringFromClass(type(of: view))
            if className.contains("Keyboard") || className.contains("UIRemoteKeyboard") || className.contains("UITextSelection") {
                return false
            }
            current = view.superview
        }
        return true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }
}

// Collapsing large-title support: header probe reports its bottom edge,
// title probe reports the large title's top edge in global coordinates.
struct HeaderBottomKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
struct TitleTopKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
}

struct LockScreenAccessoryPreview: View {
    var spec: WidgetSpec
    var state: WidgetState

    private var derived: [String: StateValue] {
        WidgetRuntime.evaluateDerived(spec: spec, values: state.values)
    }

    private var titleText: String {
        let raw = spec.accessory?.title ?? spec.title
        return WidgetRuntime.interpolate(raw, values: state.values, derived: derived, stateTypes: spec.stateTypesMap)
    }

    private var subtitleText: String {
        let raw = spec.accessory?.subtitle ?? ""
        return WidgetRuntime.interpolate(raw, values: state.values, derived: derived, stateTypes: spec.stateTypesMap)
    }

    private var currentTimeText: String {
        DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
    }

    private var circleInitials: String {
        if titleText.count <= 4 { return titleText }
        let words = titleText.split(separator: " ").filter { $0.first?.isLetter == true || $0.first?.isNumber == true }
        let initials = words.prefix(2).compactMap { $0.first }.map { String($0).uppercased() }.joined()
        return initials.isEmpty ? "•" : initials
    }

    private var symbolName: String {
        spec.accessory?.icon.map(IconRegistry.sfSymbol) ?? "sparkles"
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                Image(systemName: symbolName).font(.system(size: 12, weight: .semibold))
                Text(titleText).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            }
            .foregroundStyle(.white.opacity(0.9))

            Text(currentTimeText)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.95))

            HStack(spacing: 12) {
                // accessoryRectangular
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: symbolName).font(.caption.bold())
                        Text(titleText).font(.caption.bold()).lineLimit(1)
                    }
                    if !subtitleText.isEmpty {
                        Text(subtitleText).font(.caption2).opacity(0.85).lineLimit(1)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.16)))
                .foregroundStyle(.white)

                // accessoryCircular
                ZStack {
                    Circle().fill(.white.opacity(0.16))
                    VStack(spacing: 1) {
                        Image(systemName: symbolName).font(.system(size: 14, weight: .bold))
                        Text(circleInitials)
                            .font(.system(size: 10, weight: .bold))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                    }
                    .padding(6)
                }
                .frame(width: 54, height: 54)
                .foregroundStyle(.white)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x0F172A), Color(hex: 0x1E293B)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }
}

extension View {
    func debugScrollOnAppear(coordinator: AppCoordinator, proxy: ScrollViewProxy, id: String = "scroll-bottom") -> some View {
        onAppear {
            if coordinator.debugScrollToBottom {
                coordinator.debugScrollToBottom = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    withAnimation { proxy.scrollTo(id, anchor: .bottom) }
                }
            }
        }
    }
}
