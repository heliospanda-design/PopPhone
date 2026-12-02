import Cocoa
import CoreGraphics

let iconsetPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
try? FileManager.default.removeItem(atPath: iconsetPath)
try FileManager.default.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    let pad = s * 0.08
    let rect = CGRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let radius = s * 0.19

    // Matte Zune obsidian base
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.11, green: 0.10, blue: 0.12, alpha: 1.0),
        CGColor(red: 0.06, green: 0.06, blue: 0.07, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: s * 0.5, y: s), end: CGPoint(x: s * 0.5, y: 0), options: [])
    }

    // Zune signature magenta-to-orange left vertical bar
    let barWidth = max(2.0, s * 0.055)
    let barRect = CGRect(x: pad, y: pad, width: barWidth, height: s - pad * 2)
    let zuneColors = [
        CGColor(red: 0.925, green: 0.000, blue: 0.549, alpha: 1.0), // #EC008C Zune Magenta
        CGColor(red: 0.949, green: 0.396, blue: 0.133, alpha: 1.0)  // #F26522 Zune Orange
    ] as CFArray
    if let zuneGrad = CGGradient(colorsSpace: colorSpace, colors: zuneColors, locations: [0.0, 1.0]) {
        ctx.saveGState()
        ctx.clip(to: barRect)
        ctx.drawLinearGradient(zuneGrad, start: CGPoint(x: pad, y: s - pad), end: CGPoint(x: pad, y: pad), options: [])
        ctx.restoreGState()
    }

    // Subtle ambient glow from bottom-left
    let glowColors = [
        CGColor(red: 0.925, green: 0.000, blue: 0.549, alpha: 0.22),
        CGColor(red: 0.949, green: 0.396, blue: 0.133, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.22, y: s * 0.25),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.22, y: s * 0.25),
            endRadius: s * 0.65,
            options: []
        )
    }

    // Minimalist geometric retro handset icon in crisp white + Zune center button dot
    ctx.saveGState()
    ctx.translateBy(x: s * 0.53, y: s * 0.50)
    ctx.rotate(by: -.pi / 4.0)

    let handleW = s * 0.11
    let handleH = s * 0.44
    let cupW = s * 0.19
    let cupH = s * 0.15

    ctx.setFillColor(CGColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1.0))
    // Center handle
    let handleRect = CGRect(x: -handleW / 2, y: -handleH / 2, width: handleW, height: handleH)
    ctx.addPath(CGPath(roundedRect: handleRect, cornerWidth: handleW * 0.35, cornerHeight: handleW * 0.35, transform: nil))
    ctx.fillPath()

    // Top earpiece cup
    let topCup = CGRect(x: -cupW / 2 + s * 0.03, y: handleH / 2 - cupH * 0.65, width: cupW, height: cupH)
    ctx.addPath(CGPath(roundedRect: topCup, cornerWidth: cupH * 0.32, cornerHeight: cupH * 0.32, transform: nil))
    ctx.fillPath()

    // Bottom mouthpiece cup
    let botCup = CGRect(x: -cupW / 2 + s * 0.03, y: -handleH / 2 - cupH * 0.35, width: cupW, height: cupH)
    ctx.addPath(CGPath(roundedRect: botCup, cornerWidth: cupH * 0.32, cornerHeight: cupH * 0.32, transform: nil))
    ctx.fillPath()

    // Glowing Zune Magenta/Orange button in the middle of the handset handle
    let btnR = s * 0.038
    let btnRect = CGRect(x: -btnR, y: -btnR, width: btnR * 2, height: btnR * 2)
    ctx.saveGState()
    ctx.addEllipse(in: btnRect)
    ctx.clip()
    if let zuneGrad = CGGradient(colorsSpace: colorSpace, colors: zuneColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(zuneGrad, start: CGPoint(x: -btnR, y: btnR), end: CGPoint(x: btnR, y: -btnR), options: [])
    }
    ctx.restoreGState()

    ctx.restoreGState()

    // Subtle crisp inner border
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.12))
    ctx.setLineWidth(max(1.0, s * 0.01))
    ctx.strokePath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    if let data = renderIcon(size: px) {
        try data.write(to: URL(fileURLWithPath: "\(iconsetPath)/\(name)"))
    }
}
print("Generated iconset at \(iconsetPath)")
