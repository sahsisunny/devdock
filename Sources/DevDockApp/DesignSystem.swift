import AppKit
import DevDockCore
import SwiftUI
import UniformTypeIdentifiers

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
    public func applyToApplication() {
        let target: NSAppearance?
        switch self {
        case .system:
            target = nil
        case .light:
            target = NSAppearance(named: .aqua)
        case .dark:
            target = NSAppearance(named: .darkAqua)
        }
        NSApp?.appearance = target
        for window in NSApp?.windows ?? [] {
            window.appearance = target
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
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configureIfNeeded()
        }

        func configureIfNeeded() {
            DispatchQueue.main.async { [weak self] in
                guard let window = self?.window else { return }
                window.titlebarSeparatorStyle = .none
            }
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
    public static let cardCornerRadius: CGFloat = 12
    public static let controlCornerRadius: CGFloat = 8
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
            .padding(.horizontal, 11)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            )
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
            .padding(.horizontal, 10)
            .frame(maxWidth: maxWidth, minHeight: 34, maxHeight: 34, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            )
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
            .background(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .fill(Color.accentColor.opacity(configuration.isPressed ? 0.82 : 1.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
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
            .background(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.10 : 0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .strokeBorder(
                        isDestructive ? Color.red.opacity(0.28) : Color.primary.opacity(0.10),
                        lineWidth: 1
                    )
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
            .background(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.10 : 0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DevDockMetrics.controlCornerRadius, style: .continuous)
                    .strokeBorder(
                        isDestructive ? Color.red.opacity(0.28) : Color.primary.opacity(0.10),
                        lineWidth: 1
                    )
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
            .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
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

public struct IconBadge: View {
    public let systemImage: String
    public let color: Color
    public var size: CGFloat = 38

    public init(systemImage: String, color: Color, size: CGFloat = 38) {
        self.systemImage = systemImage
        self.color = color
        self.size = size
    }

    private var customImage: NSImage? {
        guard systemImage.hasPrefix("/") else { return nil }
        if systemImage.hasSuffix(".app") {
            return NSWorkspace.shared.icon(forFile: systemImage)
        }
        return NSImage(contentsOfFile: systemImage)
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

    private var customImage: NSImage? {
        guard icon.hasPrefix("/") else { return nil }
        let rawImage: NSImage?
        if icon.hasSuffix(".app") {
            rawImage = NSWorkspace.shared.icon(forFile: icon)
        } else {
            rawImage = NSImage(contentsOfFile: icon)
        }
        guard let rawImage else { return nil }
        return Self.resizedRoundedImage(from: rawImage, size: size)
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

    private var resolvedImage: NSImage? {
        if ide.iconName.hasPrefix("/") {
            if let img = NSImage(contentsOfFile: ide.iconName) {
                return img
            }
        }
        if let appPath = ide.applicationPath, !appPath.isEmpty, FileManager.default.fileExists(atPath: appPath) {
            return NSWorkspace.shared.icon(forFile: appPath)
        }
        if let bundleId = ide.bundleIdentifier, !bundleId.isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return nil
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
            .background(
                Capsule(style: .continuous)
                    .fill(isSelected ? color : Color.primary.opacity(0.06))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(isSelected ? color : Color.primary.opacity(0.08), lineWidth: 1)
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

public extension Date {
    var relativeFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}
