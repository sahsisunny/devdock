import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: render_dmg_bg.swift <output_png_path>\n", stderr)
    exit(1)
}

let outputPath = CommandLine.arguments[1]
let width: CGFloat = 660
let height: CGFloat = 420
let scale: CGFloat = 2

let pixelW = Int(width * scale)
let pixelH = Int(height * scale)

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: pixelW,
    pixelsHigh: pixelH,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    exit(1)
}
rep.size = NSSize(width: width, height: height)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Deep slate-indigo gradient background
let bgRect = NSRect(x: 0, y: 0, width: width, height: height)
let gradient = NSGradient(
    colors: [
        NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.14, alpha: 1.0),
        NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.23, alpha: 1.0),
        NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.16, alpha: 1.0)
    ]
)!
gradient.draw(in: bgRect, angle: -35)

// Subtle cyan-blue glow behind the center arrow
let glowCenter = NSPoint(x: width / 2, y: 205)
if let glow = NSGradient(
    colors: [
        NSColor(calibratedRed: 0.22, green: 0.62, blue: 0.98, alpha: 0.16),
        NSColor(calibratedRed: 0.22, green: 0.62, blue: 0.98, alpha: 0.0)
    ]
) {
    glow.draw(fromCenter: glowCenter, radius: 10, toCenter: glowCenter, radius: 220, options: [])
}

// Header title
let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 26, weight: .semibold),
    .foregroundColor: NSColor.white
]
let title = NSAttributedString(string: "DevDock", attributes: titleAttrs)
let titleSize = title.size()
title.draw(at: NSPoint(x: (width - titleSize.width) / 2, y: 344))

// Subtitle
let subAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13, weight: .medium),
    .foregroundColor: NSColor.white.withAlphaComponent(0.92)
]
let subtitle = NSAttributedString(string: "Drag DevDock into Applications to install", attributes: subAttrs)
let subSize = subtitle.size()
subtitle.draw(at: NSPoint(x: (width - subSize.width) / 2, y: 320))

// Subtle rounded drop zone card behind icons
let cardRect = NSRect(x: 72, y: 78, width: width - 144, height: 215)
let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 20, yRadius: 20)
NSColor.white.withAlphaComponent(0.05).setFill()
cardPath.fill()
NSColor.white.withAlphaComponent(0.12).setStroke()
cardPath.lineWidth = 1
cardPath.stroke()

// Clean frosted pill backdrops under Finder's black icon labels so they read crisply
for pillRect in [
    NSRect(x: 185 - 52, y: 98, width: 104, height: 24),
    NSRect(x: 475 - 58, y: 98, width: 116, height: 24)
] {
    let pill = NSBezierPath(roundedRect: pillRect, xRadius: 12, yRadius: 12)
    NSColor.white.withAlphaComponent(0.92).setFill()
    pill.fill()
}

// Clean frosted pill backdrops under Finder's black icon labels so they read crisply
for pillRect in [
    NSRect(x: 185 - 52, y: 98, width: 104, height: 24),
    NSRect(x: 475 - 58, y: 98, width: 116, height: 24)
] {
    let pill = NSBezierPath(roundedRect: pillRect, xRadius: 12, yRadius: 12)
    NSColor.white.withAlphaComponent(0.92).setFill()
    pill.fill()
}

// Center arrow between (185, 195) and (475, 195)
let arrowY: CGFloat = 195
let arrowPath = NSBezierPath()
arrowPath.move(to: NSPoint(x: 288, y: arrowY))
arrowPath.line(to: NSPoint(x: 372, y: arrowY))
arrowPath.move(to: NSPoint(x: 360, y: arrowY + 10))
arrowPath.line(to: NSPoint(x: 372, y: arrowY))
arrowPath.line(to: NSPoint(x: 360, y: arrowY - 10))
arrowPath.lineWidth = 2.5
arrowPath.lineCapStyle = .round
arrowPath.lineJoinStyle = .round
NSColor(calibratedRed: 0.35, green: 0.78, blue: 1.0, alpha: 0.88).setStroke()
arrowPath.stroke()

// Footer privacy note
let footerAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 11, weight: .medium),
    .foregroundColor: NSColor.white.withAlphaComponent(0.80)
]
let footer = NSAttributedString(string: "100% On-Device • Local Repos & Files Never Touched", attributes: footerAttrs)
let footerSize = footer.size()
footer.draw(at: NSPoint(x: (width - footerSize.width) / 2, y: 34))

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    exit(1)
}
try pngData.write(to: URL(fileURLWithPath: outputPath))
