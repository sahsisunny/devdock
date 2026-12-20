import AppKit
import DevDockCore
import Observation
import SwiftUI
import UniformTypeIdentifiers

@Observable
@MainActor
public final class SystemAppearanceMonitor {
    public static let shared = SystemAppearanceMonitor()

    public private(set) var systemColorScheme: ColorScheme

    @ObservationIgnored
    private var appearanceObservation: NSKeyValueObservation?
    @ObservationIgnored
    private var distributedObserver: NSObjectProtocol?

    private init() {
        self.systemColorScheme = Self.detectSystemColorScheme()
    }

    public func startIfNeeded() {
        if distributedObserver == nil {
            distributedObserver = DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
        }
        if appearanceObservation == nil, let app = NSApp {
            app.appearance = nil
            appearanceObservation = app.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
        }
        refresh()
    }

    public func refresh() {
        let detected = Self.detectSystemColorScheme()
        if systemColorScheme != detected {
            systemColorScheme = detected
        }
    }

    public func resolvedColorScheme(for mode: AppearanceMode) -> ColorScheme {
        switch mode {
        case .system: return systemColorScheme
        case .light: return .light
        case .dark: return .dark
        }
    }

    private static func detectSystemColorScheme() -> ColorScheme {
        if let app = NSApp, app.appearance == nil {
            let match = app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua ? .dark : .light
        }
        let style = UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
        return style == "Dark" ? .dark : .light
    }
}

public enum AppearanceMode: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    @MainActor
    public var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    @MainActor
    public func applyToApplication() {
        // Keep NSApp.appearance nil so the macOS menu bar status item and
        // SystemAppearanceMonitor always track the system appearance.
        NSApp?.appearance = nil
        SystemAppearanceMonitor.shared.startIfNeeded()
        let resolvedScheme = SystemAppearanceMonitor.shared.resolvedColorScheme(for: self)
        let target = NSAppearance(named: resolvedScheme == .dark ? .darkAqua : .aqua)
        for window in NSApp?.windows ?? [] {
            let className = NSStringFromClass(type(of: window))
            if className.contains("StatusBar") {
                window.appearance = nil
            } else {
                window.appearance = target
                window.viewsNeedDisplay = true
                window.contentView?.needsDisplay = true
                window.contentView?.superview?.needsDisplay = true
            }
        }
    }
}

public struct WindowTitlebarConfigurator: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> NSView {
        let view = TitlebarObserverView()
        view.configureIfNeeded()
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? TitlebarObserverView)?.configureIfNeeded()
    }

    private final class TitlebarObserverView: NSView {
        nonisolated(unsafe) private var eventMonitor: Any?
        private weak var observedWindow: NSWindow?

        deinit {
            if let eventMonitor {
                NSEvent.removeMonitor(eventMonitor)
            }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configureIfNeeded()
        }

        func configureIfNeeded() {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                guard let window = self.window else {
                    self.removeEventMonitor()
                    self.observedWindow = nil
                    return
                }
                window.titlebarSeparatorStyle = .none
                window.titleVisibility = .hidden
                window.isMovable = true
                window.collectionBehavior.insert(.fullScreenPrimary)
                self.installEventMonitorIfNeeded(for: window)
            }
        }

        private func installEventMonitorIfNeeded(for window: NSWindow) {
            if observedWindow === window, eventMonitor != nil {
                return
            }
            removeEventMonitor()
            observedWindow = window
            eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self, weak window] event in
                guard let self, let window, event.window === window else {
                    return event
                }
                return self.handleTitlebarMouseDown(event, in: window)
            }
        }

        private func removeEventMonitor() {
            if let eventMonitor {
                NSEvent.removeMonitor(eventMonitor)
                self.eventMonitor = nil
            }
        }

        private func handleTitlebarMouseDown(_ event: NSEvent, in window: NSWindow) -> NSEvent? {
            guard event.clickCount == 2,
                  event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
                  window.isVisible,
                  window.attachedSheet == nil,
                  NSApp.modalWindow == nil,
                  !window.styleMask.contains(.fullScreen) else {
                return event
            }

            let location = event.locationInWindow
            guard isPointInTitlebar(location, in: window) else {
                return event
            }

            if isInteractiveControl(at: location, in: window) {
                return event
            }

            let action = UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") ?? "Maximize"
            switch action {
            case "None":
                return event
            case "Minimize":
                DispatchQueue.main.async { [weak window] in
                    window?.performMiniaturize(nil)
                }
                return nil
            default:
                // Covers "Maximize", "Fill", and unset default on macOS.
                DispatchQueue.main.async { [weak window] in
                    window?.performZoom(nil)
                }
                return nil
            }
        }

        private func isPointInTitlebar(_ point: NSPoint, in window: NSWindow) -> Bool {
            let windowHeight = window.frame.height
            let contentTop = window.contentLayoutRect.maxY
            let measuredTitlebarHeight = windowHeight - contentTop

            let titlebarBottom: CGFloat
            if measuredTitlebarHeight >= 24 {
                titlebarBottom = contentTop
            } else if let safeTop = window.contentView?.safeAreaInsets.top, safeTop >= 24 {
                titlebarBottom = windowHeight - safeTop
            } else {
                titlebarBottom = windowHeight - 52
            }

            return point.y >= titlebarBottom && point.y <= windowHeight
        }

        private func isInteractiveControl(at point: NSPoint, in window: NSWindow) -> Bool {
            guard let rootView = window.contentView?.superview ?? window.contentView else {
                return false
            }
            let hitPoint = rootView.convert(point, from: nil)
            var current: NSView? = rootView.hitTest(hitPoint)
            while let view = current {
                if view is NSControl {
                    return true
                }
                let className = NSStringFromClass(type(of: view))
                if className.contains("Button") || className.contains("TextField") || className.contains("SearchField") || className.contains("Segmented") {
                    return true
                }
                current = view.superview
            }
            return false
        }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (59, 130, 246)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

public enum DevDockMetrics {
    /// Apple macOS 26+ Liquid Glass concentric corner radii (always `style: .continuous`).
    public static let modalCornerRadius: CGFloat = 20
    public static let cardCornerRadius: CGFloat = 16
    public static let compactCardCornerRadius: CGFloat = 14
    public static let listRowCornerRadius: CGFloat = 12
    public static let controlCornerRadius: CGFloat = 12
    public static let chipCornerRadius: CGFloat = 8
    public static let cardPadding: CGFloat = 16
    public static let pagePadding: CGFloat = 24
    public static let sectionSpacing: CGFloat = 20
    public static let gridSpacing: CGFloat = 14
}

public struct DevDockTextFieldStyle: TextFieldStyle {
    public init() {}

    public func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(
                Capsule(style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            )
    }
}

public extension View {
    /// Applies native macOS 26+ Liquid Glass for floating controls and navigation chrome,
    /// falling back to the provided solid/translucent background on macOS 14–15.
    @ViewBuilder
    func devDockGlass<S: InsettableShape, Fallback: ShapeStyle>(
        in shape: S,
        interactive: Bool = false,
        tint: Color? = nil,
        fallbackFill: Fallback,
        fallbackBorder: Color = Color.primary.opacity(0.10),
        borderWidth: CGFloat = 1
    ) -> some View {
        if #available(macOS 26.0, *) {
            let baseGlass: Glass = tint.map { Glass.regular.tint($0) } ?? .regular
            let resolvedGlass: Glass = interactive ? baseGlass.interactive() : baseGlass
            self.glassEffect(resolvedGlass, in: shape)
        } else {
            self
                .background(shape.fill(fallbackFill))
                .overlay(shape.strokeBorder(fallbackBorder, lineWidth: borderWidth))
        }
    }
}

public struct DevDockSelectBox<Content: View>: View {
    private let maxWidth: CGFloat?
    private let content: Content

    public init(maxWidth: CGFloat? = .infinity, @ViewBuilder content: () -> Content) {
        self.maxWidth = maxWidth
        self.content = content()
    }

    public var body: some View {
        content
            .labelsHidden()
            .buttonStyle(.borderless)
            .font(.system(size: 13))
            .padding(.horizontal, 12)
            .frame(maxWidth: maxWidth, minHeight: 34, maxHeight: 34, alignment: .leading)
            .devDockGlass(
                in: Capsule(style: .continuous),
                interactive: true,
                fallbackFill: Color(nsColor: .textBackgroundColor),
                fallbackBorder: Color.primary.opacity(0.12)
            )
    }
}

public struct DevDockSegmentedPicker<Option: Hashable>: View {
    public let options: [Option]
    @Binding public var selection: Option
    private let label: (Option) -> String
    @Namespace private var thumbNamespace

    public init(
        options: [Option],
        selection: Binding<Option>,
        label: @escaping (Option) -> String
    ) {
        self.options = options
        self._selection = selection
        self.label = label
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background {
                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(Color.accentColor)
                                    .shadow(color: Color.accentColor.opacity(0.28), radius: 3, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "activeSegment", in: thumbNamespace)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .devDockGlass(
            in: Capsule(style: .continuous),
            interactive: false,
            fallbackFill: Color.primary.opacity(0.06),
            fallbackBorder: Color.primary.opacity(0.10)
        )
    }
}

public struct DevDockCheckboxStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.78)) {
                configuration.isOn.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            configuration.isOn
                            ? Color.accentColor
                            : Color(nsColor: .textBackgroundColor)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(
                                    configuration.isOn
                                    ? Color.accentColor
                                    : Color.primary.opacity(0.24),
                                    lineWidth: 1.25
                                )
                        )
                        .shadow(
                            color: configuration.isOn ? Color.accentColor.opacity(0.25) : Color.black.opacity(0.04),
                            radius: configuration.isOn ? 3 : 1,
                            x: 0,
                            y: 1
                        )

                    if configuration.isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .frame(width: 17, height: 17)

                configuration.label
                    .foregroundStyle(.primary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

public struct DevDockFormRow<Content: View>: View {
    public let label: String
    private let content: Content

    public init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 16) {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 120, alignment: .leading)
            content
        }
    }
}

public struct DevDockPrimaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 12.5, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 11 : 14)
            .frame(height: compact ? 28 : 34)
            .devDockGlass(
                in: Capsule(style: .continuous),
                interactive: true,
                tint: Color.accentColor.opacity(configuration.isPressed ? 0.62 : 0.74),
                fallbackFill: Color.accentColor.opacity(configuration.isPressed ? 0.82 : 1.0),
                fallbackBorder: Color.white.opacity(0.18),
                borderWidth: 0.75
            )
    }
}

public struct DevDockSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false
    var isDestructive: Bool = false

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 12.5, weight: .medium))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(isDestructive ? Color.red : Color.primary)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(height: compact ? 28 : 34)
            .devDockGlass(
                in: Capsule(style: .continuous),
                interactive: true,
                tint: isDestructive ? Color.red.opacity(0.22) : nil,
                fallbackFill: Color.primary.opacity(configuration.isPressed ? 0.10 : 0.06),
                fallbackBorder: isDestructive ? Color.red.opacity(0.28) : Color.primary.opacity(0.10)
            )
    }
}

public struct DevDockIconButtonStyle: ButtonStyle {
    var size: CGFloat = 34
    var isDestructive: Bool = false

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size <= 28 ? 12 : 13.5, weight: .medium))
            .foregroundStyle(isDestructive ? Color.red : Color.primary)
            .frame(width: size, height: size)
            .devDockGlass(
                in: Capsule(style: .continuous),
                interactive: true,
                tint: isDestructive ? Color.red.opacity(0.22) : nil,
                fallbackFill: Color.primary.opacity(configuration.isPressed ? 0.10 : 0.06),
                fallbackBorder: isDestructive ? Color.red.opacity(0.28) : Color.primary.opacity(0.10)
            )
    }
}

public struct PageHeader<Actions: View>: View {
    public let title: String
    public let subtitle: String
    public var icon: String? = nil
    public var iconColor: Color = .accentColor
    private let actions: Actions

    public init(
        title: String,
        subtitle: String,
        icon: String? = nil,
        iconColor: Color = .accentColor,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.iconColor = iconColor
        self.actions = actions()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 14) {
            if let icon {
                IconBadge(systemImage: icon, color: iconColor, size: 42)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                actions
            }
            .layoutPriority(1)
        }
    }
}

public struct SurfaceCard<Content: View>: View {
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let isHighlighted: Bool
    private let topAccentColor: Color?
    private let content: Content

    public init(
        padding: CGFloat = DevDockMetrics.cardPadding,
        cornerRadius: CGFloat = DevDockMetrics.cardCornerRadius,
        isHighlighted: Bool = false,
        topAccentColor: Color? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.isHighlighted = isHighlighted
        self.topAccentColor = topAccentColor
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(alignment: .top) {
                if let topAccentColor {
                    LinearGradient(
                        colors: [topAccentColor.opacity(0.95), topAccentColor.opacity(0.4)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(height: 2)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isHighlighted ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.10),
                        lineWidth: isHighlighted ? 1.25 : 1
                    )
            )
            .shadow(color: Color.black.opacity(0.04), radius: 3, x: 0, y: 1)
    }
}

public struct StatusPill: View {
    public let title: String
    public let systemImage: String?
    public let color: Color

    public init(title: String, systemImage: String? = nil, color: Color) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
            }
            Text(title)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(0.14))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(color.opacity(0.22), lineWidth: 0.75)
        )
    }
}

public struct KPICard: View {
    public let title: String
    public let value: String
    public let subtitle: String
    public let systemImage: String
    public let color: Color

    public init(title: String, value: String, subtitle: String, systemImage: String, color: Color) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.color = color
    }

    public var body: some View {
        SurfaceCard(padding: 14, cornerRadius: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(color)
                        .frame(width: 28, height: 28)
                        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Text(value)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// Main-actor in-memory cache for resolved app/file icons, resized compact icons,
/// IDE application icons, and sampled dominant accent colors.
@MainActor
public final class DevDockImageCache {
    public static let shared = DevDockImageCache()

    private enum CacheEntry<Value> {
        case missing
        case value(Value)
    }

    private var iconCache: [String: CacheEntry<NSImage>] = [:]
    private var compactIconCache: [String: CacheEntry<NSImage>] = [:]
    private var ideIconCache: [String: CacheEntry<NSImage>] = [:]
    private var accentColorCache: [String: CacheEntry<Color>] = [:]

    private init() {}

    public func iconImage(for path: String) -> NSImage? {
        guard path.hasPrefix("/") else { return nil }
        if let entry = iconCache[path] {
            switch entry {
            case .missing: return nil
            case .value(let image): return image
            }
        }
        let resolved: NSImage?
        if path.hasSuffix(".app") {
            resolved = NSWorkspace.shared.icon(forFile: path)
        } else {
            resolved = NSImage(contentsOfFile: path)
        }
        if let resolved {
            iconCache[path] = .value(resolved)
        } else {
            iconCache[path] = .missing
        }
        return resolved
    }

    public func compactIcon(for path: String, size: CGFloat) -> NSImage? {
        guard path.hasPrefix("/") else { return nil }
        let key = "\(path)#\(Int(size))"
        if let entry = compactIconCache[key] {
            switch entry {
            case .missing: return nil
            case .value(let image): return image
            }
        }
        guard let rawImage = iconImage(for: path) else {
            compactIconCache[key] = .missing
            return nil
        }
        let resized = Self.resizedRoundedImage(from: rawImage, size: size)
        compactIconCache[key] = .value(resized)
        return resized
    }

    public func ideIcon(for ide: IDEConfiguration) -> NSImage? {
        let key = "\(ide.id)|\(ide.iconName)|\(ide.applicationPath ?? "")|\(ide.bundleIdentifier ?? "")"
        if let entry = ideIconCache[key] {
            switch entry {
            case .missing: return nil
            case .value(let image): return image
            }
        }
        var resolved: NSImage?
        if ide.iconName.hasPrefix("/") {
            resolved = iconImage(for: ide.iconName)
        }
        if resolved == nil,
           let appPath = ide.applicationPath,
           !appPath.isEmpty,
           FileManager.default.fileExists(atPath: appPath) {
            resolved = NSWorkspace.shared.icon(forFile: appPath)
        }
        if resolved == nil,
           let bundleId = ide.bundleIdentifier,
           !bundleId.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            resolved = NSWorkspace.shared.icon(forFile: url.path)
        }
        if let resolved {
            ideIconCache[key] = .value(resolved)
        } else {
            ideIconCache[key] = .missing
        }
        return resolved
    }

    public func dominantAccentColor(for path: String) -> Color? {
        guard path.hasPrefix("/") else { return nil }
        if let entry = accentColorCache[path] {
            switch entry {
            case .missing: return nil
            case .value(let color): return color
            }
        }
        let resolved = iconImage(for: path)?.dominantAccentColor()
        if let resolved {
            accentColorCache[path] = .value(resolved)
        } else {
            accentColorCache[path] = .missing
        }
        return resolved
    }

    private static func resizedRoundedImage(from source: NSImage, size: CGFloat) -> NSImage {
        let targetSize = NSSize(width: size, height: size)
        return NSImage(size: targetSize, flipped: false) { rect in
            let radius = size * 0.25
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).addClip()

            let srcSize = source.size
            guard srcSize.width > 0, srcSize.height > 0 else { return false }
            let scale = max(rect.width / srcSize.width, rect.height / srcSize.height)
            let drawWidth = srcSize.width * scale
            let drawHeight = srcSize.height * scale
            let drawRect = NSRect(
                x: (rect.width - drawWidth) / 2,
                y: (rect.height - drawHeight) / 2,
                width: drawWidth,
                height: drawHeight
            )
            source.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
            return true
        }
    }
}

public struct IconBadge: View {
    public let systemImage: String
    public let color: Color
    public var size: CGFloat = 38

    public init(systemImage: String, color: Color, size: CGFloat = 38) {
        self.systemImage = systemImage
        self.color = color
        self.size = size
    }

    @MainActor
    private var customImage: NSImage? {
        DevDockImageCache.shared.iconImage(for: systemImage)
    }

    public var body: some View {
        Group {
            if let nsImage = customImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: size, height: size)
                    .background(
                        LinearGradient(
                            colors: [color.opacity(0.22), color.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    )
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(color.opacity(0.25), lineWidth: 1)
        )
    }
}

public struct CompactIconView: View {
    public let icon: String
    public let color: Color
    public var size: CGFloat = 18

    public init(icon: String, color: Color = .primary, size: CGFloat = 18) {
        self.icon = icon
        self.color = color
        self.size = size
    }

    @MainActor
    private var customImage: NSImage? {
        DevDockImageCache.shared.compactIcon(for: icon, size: size)
    }

    public var body: some View {
        if let img = customImage {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous))
        } else {
            Image(systemName: icon)
                .font(.system(size: size * 0.78, weight: .medium))
                .foregroundStyle(color)
                .frame(width: size, height: size)
        }
    }
}

public struct IDEIconView: View {
    public let ide: IDEConfiguration
    public var size: CGFloat = 24

    public init(ide: IDEConfiguration, size: CGFloat = 24) {
        self.ide = ide
        self.size = size
    }

    @MainActor
    private var resolvedImage: NSImage? {
        DevDockImageCache.shared.ideIcon(for: ide)
    }

    public var body: some View {
        if let img = resolvedImage {
            Image(nsImage: img)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        } else {
            Image(systemName: ide.iconName)
                .font(.system(size: size * 0.65, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: size, height: size)
        }
    }
}

public struct GitHubMarkView: View {
    public var size: CGFloat = 13

    public init(size: CGFloat = 13) {
        self.size = size
    }

    private static let templateImage: NSImage? = {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="black">
          <path d="M12 .297c-6.63 0-12 5.373-12 12 0 5.303 3.438 9.8 8.205 11.385.6.113.82-.258.82-.577 0-.285-.01-1.04-.015-2.04-3.338.724-4.042-1.61-4.042-1.61C4.422 18.07 3.633 17.7 3.633 17.7c-1.087-.744.084-.729.084-.729 1.205.084 1.838 1.236 1.838 1.236 1.07 1.835 2.809 1.305 3.495.998.108-.776.417-1.305.76-1.605-2.665-.3-5.466-1.332-5.466-5.93 0-1.31.465-2.38 1.235-3.22-.135-.303-.54-1.523.105-3.176 0 0 1.005-.322 3.3 1.23.96-.267 1.98-.399 3-.405 1.02.006 2.04.138 3 .405 2.28-1.552 3.285-1.23 3.285-1.23.645 1.653.24 2.873.12 3.176.765.84 1.23 1.91 1.23 3.22 0 4.61-2.805 5.625-5.475 5.92.42.36.81 1.096.81 2.22 0 1.606-.015 2.896-.015 3.286 0 .315.21.69.825.57C20.565 22.092 24 17.592 24 12.297c0-6.627-5.373-12-12-12"/>
        </svg>
        """
        guard let data = svg.data(using: .utf8), let image = NSImage(data: data) else {
            return nil
        }
        image.isTemplate = true
        return image
    }()

    public var body: some View {
        if let image = Self.templateImage {
            Image(nsImage: image)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "link")
                .font(.system(size: size * 0.8, weight: .medium))
                .frame(width: size, height: size)
        }
    }
}

@MainActor
public func pickAndStoreCustomIconImage() -> String? {
    let panel = NSOpenPanel()
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.allowedContentTypes = [.image, .icns]
    panel.prompt = "Choose Icon Image"
    guard panel.runModal() == .OK, let sourceURL = panel.url else { return nil }

    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let iconsDir = appSupport.appendingPathComponent("DevDock/icons", isDirectory: true)
    try? FileManager.default.createDirectory(at: iconsDir, withIntermediateDirectories: true)

    let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension
    let destURL = iconsDir.appendingPathComponent("\(UUID().uuidString).\(ext)")
    do {
        try FileManager.default.copyItem(at: sourceURL, to: destURL)
        return destURL.path
    } catch {
        return sourceURL.path
    }
}

@MainActor
public func promptAndCreateShortcut(store: DevDockStore, project: Project) {
    let panel = NSSavePanel()
    panel.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
    panel.nameFieldStringValue = "\(project.name).app"
    panel.allowedContentTypes = [.applicationBundle]
    panel.canCreateDirectories = true
    panel.prompt = "Create Shortcut"
    if panel.runModal() == .OK, let url = panel.url {
        store.createShortcut(for: project, at: url)
    }
}

public extension NSImage {
    func dominantAccentColor() -> Color? {
        let targetSize = NSSize(width: 12, height: 12)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(targetSize.width),
            pixelsHigh: Int(targetSize.height),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw(in: NSRect(origin: .zero, size: targetSize), from: .zero, operation: .copy, fraction: 1.0)
        NSGraphicsContext.restoreGraphicsState()

        var totalR: CGFloat = 0
        var totalG: CGFloat = 0
        var totalB: CGFloat = 0
        var totalWeight: CGFloat = 0

        for y in 0..<Int(targetSize.height) {
            for x in 0..<Int(targetSize.width) {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let a = color.alphaComponent
                guard a > 0.25 else { continue }
                let r = color.redComponent
                let g = color.greenComponent
                let b = color.blueComponent
                let maxC = max(r, g, b)
                let minC = min(r, g, b)
                let saturation = maxC > 0 ? (maxC - minC) / maxC : 0
                let brightness = maxC
                // Prefer colorful, non-black/non-white pixels
                guard brightness > 0.12 else { continue }
                let weight = a * (0.3 + saturation * 2.0) * (brightness < 0.92 ? 1.0 : 0.3)
                totalR += r * weight
                totalG += g * weight
                totalB += b * weight
                totalWeight += weight
            }
        }

        guard totalWeight > 0 else { return nil }
        return Color(
            .sRGB,
            red: Double(totalR / totalWeight),
            green: Double(totalG / totalWeight),
            blue: Double(totalB / totalWeight),
            opacity: 1.0
        )
    }
}

public struct SectionHeader: View {
    public let title: String
    public let systemImage: String
    public let color: Color
    public var count: Int? = nil

    public init(title: String, systemImage: String, color: Color, count: Int? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.count = count
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 16, weight: .semibold))
            if let count {
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.08), in: Capsule())
            }
        }
    }
}

public struct FilterChip: View {
    public let title: String
    public var systemImage: String? = nil
    public let color: Color
    public let isSelected: Bool
    public let action: () -> Void

    public init(title: String, systemImage: String? = nil, color: Color, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .devDockGlass(
                in: Capsule(style: .continuous),
                interactive: true,
                tint: isSelected ? color.opacity(0.85) : nil,
                fallbackFill: isSelected ? color : Color.primary.opacity(0.06),
                fallbackBorder: isSelected ? color : Color.primary.opacity(0.08)
            )
        }
        .buttonStyle(.plain)
    }
}

private final class EscapeHostWindowHolder {
    weak var window: NSWindow?
}

private final class EscapeWindowObserverView: NSView {
    weak var holder: EscapeHostWindowHolder?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        holder?.window = window
    }
}

private struct EscapeWindowReader: NSViewRepresentable {
    let holder: EscapeHostWindowHolder

    func makeNSView(context: Context) -> EscapeWindowObserverView {
        let view = EscapeWindowObserverView()
        view.holder = holder
        return view
    }

    func updateNSView(_ nsView: EscapeWindowObserverView, context: Context) {
        nsView.holder = holder
        holder.window = nsView.window
    }
}

public struct DismissOnEscapeModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    @State private var monitor: Any?
    @State private var windowHolder = EscapeHostWindowHolder()

    public func body(content: Content) -> some View {
        content
            .background(
                EscapeWindowReader(holder: windowHolder)
                    .frame(width: 0, height: 0)
            )
            .onAppear {
                guard monitor == nil else { return }
                let holder = windowHolder
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    guard event.keyCode == 53,
                          event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
                          NSApp.modalWindow == nil,
                          let hostWindow = holder.window,
                          hostWindow.isKeyWindow,
                          hostWindow.attachedSheet == nil else {
                        return event
                    }
                    Task { @MainActor in
                        dismiss()
                    }
                    return nil
                }
            }
            .onDisappear {
                if let monitor {
                    NSEvent.removeMonitor(monitor)
                    self.monitor = nil
                }
            }
    }
}

public extension View {
    func dismissOnEscape() -> some View {
        modifier(DismissOnEscapeModifier())
    }
}

private final class RelativeFormatterBox: @unchecked Sendable {
    static let shared = RelativeFormatterBox()

    private let lock = NSLock()
    private let formatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    func string(for date: Date, relativeTo referenceDate: Date = Date()) -> String {
        lock.lock()
        defer { lock.unlock() }
        return formatter.localizedString(for: date, relativeTo: referenceDate)
    }
}

public extension Date {
    var relativeFormatted: String {
        RelativeFormatterBox.shared.string(for: self)
    }
}

public struct DevDockFlowLayout: Layout {
    public var spacing: CGFloat

    public init(spacing: CGFloat = 6) {
        self.spacing = spacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxUsedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            maxUsedWidth = max(maxUsedWidth, currentX + size.width)
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxUsedWidth, height: currentY + rowHeight)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
