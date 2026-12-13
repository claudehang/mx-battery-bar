import AppKit
import CoreGraphics
import Foundation
import SwiftUI

// MARK: - Apple Continuous Squircle Path

func appleSquirclePath(in rect: CGRect, cornerRadius: CGFloat) -> CGPath {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return shape.path(in: rect).cgPath
}

// MARK: - Icon Rendering (1024x1024 master canvas)

func renderMasterIcon(size: CGFloat = 1024) -> NSBitmapImageRep {
    let pixelSize = Int(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    nsCtx.imageInterpolation = .high
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS HIG standard icon grid: 824x824 centered in 1024x1024
    let scale = size / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let cornerRadius: CGFloat = 185.4
    let tilePath = appleSquirclePath(in: tileRect, cornerRadius: cornerRadius)

    // 1. Subtle macOS standard drop shadow behind the squircle
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14),
        blur: 26,
        color: NSColor(calibratedWhite: 0.0, alpha: 0.24).cgColor
    )
    ctx.addPath(tilePath)
    ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.72, blue: 0.36, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // 2. Clipped interior of squircle
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()

    let cs = CGColorSpaceCreateDeviceRGB()

    // Rich Apple-style emerald green vertical gradient (brighter top, deeper bottom)
    let bgColors = [
        NSColor(calibratedRed: 0.26, green: 0.90, blue: 0.47, alpha: 1.0).cgColor, // #42E678 top
        NSColor(calibratedRed: 0.11, green: 0.76, blue: 0.38, alpha: 1.0).cgColor, // #1CC261 mid
        NSColor(calibratedRed: 0.03, green: 0.50, blue: 0.26, alpha: 1.0).cgColor  // #088042 bottom
    ] as CFArray
    let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.52, 1.0])!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: 512, y: 924),
        end: CGPoint(x: 512, y: 100),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // Soft top-center ambient liquid-glass sheen
    let glowColors = [
        NSColor(calibratedRed: 0.85, green: 1.0, blue: 0.90, alpha: 0.28).cgColor,
        NSColor(calibratedRed: 0.50, green: 1.0, blue: 0.70, alpha: 0.08).cgColor,
        NSColor(calibratedRed: 0.50, green: 1.0, blue: 0.70, alpha: 0.0).cgColor
    ] as CFArray
    let glowGrad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 0.45, 1.0])!
    ctx.drawRadialGradient(
        glowGrad,
        startCenter: CGPoint(x: 512, y: 900),
        startRadius: 0,
        endCenter: CGPoint(x: 512, y: 760),
        endRadius: 560,
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // Subtle bottom inner depth vignette for tactile polish
    let vignetteColors = [
        NSColor(calibratedRed: 0.0, green: 0.22, blue: 0.12, alpha: 0.0).cgColor,
        NSColor(calibratedRed: 0.0, green: 0.20, blue: 0.10, alpha: 0.22).cgColor
    ] as CFArray
    let vignetteGrad = CGGradient(colorsSpace: cs, colors: vignetteColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        vignetteGrad,
        start: CGPoint(x: 512, y: 360),
        end: CGPoint(x: 512, y: 100),
        options: [.drawsAfterEndLocation]
    )

    // 3. Battery Progress Ring (Apple Battery Widget signature motif)
    let center = CGPoint(x: 512, y: 512)
    let ringRadius: CGFloat = 268
    let ringLineWidth: CGFloat = 56

    // Translucent track ring
    ctx.saveGState()
    ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.24).cgColor)
    ctx.setLineWidth(ringLineWidth)
    ctx.strokePath()
    ctx.restoreGState()

    // Active progress arc (80%, starting at 12 o'clock clockwise)
    let startAngle = CGFloat.pi / 2.0
    let sweepFraction: CGFloat = 0.80
    let endAngle = startAngle - (.pi * 2.0 * sweepFraction)

    let arcPath = CGMutablePath()
    arcPath.addArc(center: center, radius: ringRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
    let strokedArc = arcPath.copy(strokingWithWidth: ringLineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)

    // Soft elevated shadow under the bright arc
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -10),
        blur: 22,
        color: NSColor(calibratedRed: 0.0, green: 0.26, blue: 0.12, alpha: 0.28).cgColor
    )
    ctx.addPath(strokedArc)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Fill active arc with crisp luminous white-to-mint gradient
    ctx.saveGState()
    ctx.addPath(strokedArc)
    ctx.clip()
    let arcColors = [
        NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.90, green: 1.0, blue: 0.94, alpha: 0.96).cgColor
    ] as CFArray
    let arcGrad = CGGradient(colorsSpace: cs, colors: arcColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        arcGrad,
        start: CGPoint(x: 512, y: 820),
        end: CGPoint(x: 512, y: 204),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    // 4. Center Peripherals Pair: Keyboard (left) + Mouse (right), optically centered at (512, 512)
    // Crisp, legible geometry even at 64px launcher grid size.
    let kbW: CGFloat = 220
    let kbH: CGFloat = 148
    let msW: CGFloat = 98
    let msH: CGFloat = 158
    let gap: CGFloat = 24
    let totalW = kbW + gap + msW
    let startX = center.x - totalW / 2.0

    let kbRect = CGRect(x: startX, y: center.y - kbH / 2.0, width: kbW, height: kbH)
    let msRect = CGRect(x: startX + kbW + gap, y: center.y - msH / 2.0, width: msW, height: msH)

    // Draw Keyboard with bold, clean 4-column keycap cutouts using even-odd fill
    let kbCompound = CGMutablePath()
    kbCompound.addPath(appleSquirclePath(in: kbRect, cornerRadius: 32))

    let padX: CGFloat = 22
    let padTop: CGFloat = 24
    let padBot: CGFloat = 24
    let innerW = kbW - padX * 2
    let innerH = kbH - padTop - padBot
    let rowGap: CGFloat = 13
    let keyH = (innerH - rowGap * 2) / 3.0
    let keyGap: CGFloat = 12

    // Row 1 (top): 4 clean keys
    let row1Y = kbRect.maxY - padTop - keyH
    let cols = 4
    let keyW = (innerW - keyGap * CGFloat(cols - 1)) / CGFloat(cols)
    for i in 0..<cols {
        let kx = kbRect.minX + padX + CGFloat(i) * (keyW + keyGap)
        kbCompound.addRoundedRect(in: CGRect(x: kx, y: row1Y, width: keyW, height: keyH), cornerWidth: 7.5, cornerHeight: 7.5)
    }

    // Row 2 (middle): 4 clean keys
    let row2Y = row1Y - rowGap - keyH
    for i in 0..<cols {
        let kx = kbRect.minX + padX + CGFloat(i) * (keyW + keyGap)
        kbCompound.addRoundedRect(in: CGRect(x: kx, y: row2Y, width: keyW, height: keyH), cornerWidth: 7.5, cornerHeight: 7.5)
    }

    // Row 3 (bottom): left mod + wide spacebar + right mod
    let row3Y = row2Y - rowGap - keyH
    let sideW = keyW * 0.88
    let spaceW = innerW - sideW * 2 - keyGap * 2
    kbCompound.addRoundedRect(in: CGRect(x: kbRect.minX + padX, y: row3Y, width: sideW, height: keyH), cornerWidth: 7.5, cornerHeight: 7.5)
    kbCompound.addRoundedRect(in: CGRect(x: kbRect.minX + padX + sideW + keyGap, y: row3Y, width: spaceW, height: keyH), cornerWidth: 7.5, cornerHeight: 7.5)
    kbCompound.addRoundedRect(in: CGRect(x: kbRect.maxX - padX - sideW, y: row3Y, width: sideW, height: keyH), cornerWidth: 7.5, cornerHeight: 7.5)

    // Draw Mouse with crisp scroll wheel cutout
    let msCompound = CGMutablePath()
    msCompound.addRoundedRect(in: msRect, cornerWidth: msW / 2.0, cornerHeight: msW / 2.0)

    let wheelW: CGFloat = 16
    let wheelH: CGFloat = 38
    let wheelRect = CGRect(
        x: msRect.midX - wheelW / 2.0,
        y: msRect.maxY - 24 - wheelH,
        width: wheelW,
        height: wheelH
    )
    msCompound.addRoundedRect(in: wheelRect, cornerWidth: wheelW / 2.0, cornerHeight: wheelW / 2.0)

    // Fill both peripherals with soft elevation shadow + luminous white gradient
    let drawPeripheral: (CGPath) -> Void = { path in
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -8),
            blur: 18,
            color: NSColor(calibratedRed: 0.0, green: 0.25, blue: 0.11, alpha: 0.28).cgColor
        )
        ctx.addPath(path)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip(using: .evenOdd)
        let pColors = [
            NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.98).cgColor,
            NSColor(calibratedRed: 0.88, green: 0.99, blue: 0.93, alpha: 0.95).cgColor
        ] as CFArray
        let pGrad = CGGradient(colorsSpace: cs, colors: pColors, locations: [0.0, 1.0])!
        ctx.drawLinearGradient(
            pGrad,
            start: CGPoint(x: 512, y: 600),
            end: CGPoint(x: 512, y: 420),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    drawPeripheral(kbCompound)
    drawPeripheral(msCompound)

    // 5. Crisp Liquid Glass inner rim highlight around squircle perimeter
    let rimInsetRect = tileRect.insetBy(dx: 2.0, dy: 2.0)
    let rimPath = appleSquirclePath(in: rimInsetRect, cornerRadius: cornerRadius - 2.0)
    let strokedRim = rimPath.copy(strokingWithWidth: 4.0, lineCap: .round, lineJoin: .round, miterLimit: 10)
    ctx.saveGState()
    ctx.addPath(strokedRim)
    ctx.clip()
    let rimColors = [
        NSColor(calibratedWhite: 1.0, alpha: 0.45).cgColor,
        NSColor(calibratedWhite: 1.0, alpha: 0.14).cgColor,
        NSColor(calibratedWhite: 1.0, alpha: 0.06).cgColor,
        NSColor(calibratedWhite: 1.0, alpha: 0.22).cgColor
    ] as CFArray
    let rimGrad = CGGradient(colorsSpace: cs, colors: rimColors, locations: [0.0, 0.35, 0.78, 1.0])!
    ctx.drawLinearGradient(
        rimGrad,
        start: CGPoint(x: 512, y: 924),
        end: CGPoint(x: 512, y: 100),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    ctx.restoreGState() // end squircle clip
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

// MARK: - Resizing & Export Helpers

func resizedBitmap(from source: NSImage, pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixels, height: pixels)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    ctx.imageInterpolation = .high
    NSGraphicsContext.current = ctx
    source.draw(
        in: NSRect(x: 0, y: 0, width: pixels, height: pixels),
        from: .zero,
        operation: .copy,
        fraction: 1.0
    )
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

// MARK: - Main

let args = CommandLine.arguments
let outputDir = args.count > 1 ? args[1] : "Resources"
let makePreview = args.contains("--preview")

let masterRep = renderMasterIcon(size: 1024)
let masterData = masterRep.representation(using: .png, properties: [:])!
let masterImage = NSImage(data: masterData)!

let fm = FileManager.default
let iconsetURL = URL(fileURLWithPath: outputDir).appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: iconsetURL)
try fm.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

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

for (filename, px) in specs {
    let data = (px == 1024) ? masterData : resizedBitmap(from: masterImage, pixels: px)
    try data.write(to: iconsetURL.appendingPathComponent(filename))
}

let icnsURL = URL(fileURLWithPath: outputDir).appendingPathComponent("AppIcon.icns")
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetURL.path, "-o", icnsURL.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}
try? fm.removeItem(at: iconsetURL)
print("Generated \(icnsURL.path)")

if makePreview {
    // Render a side-by-side comparison grid matching the macOS Applications launcher
    let W = 900, H = 360
    let prev = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: W * 2, pixelsHigh: H * 2,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    prev.size = NSSize(width: W, height: H)
    NSGraphicsContext.saveGraphicsState()
    let pCtx = NSGraphicsContext(bitmapImageRep: prev)!
    pCtx.imageInterpolation = .high
    NSGraphicsContext.current = pCtx

    NSColor(calibratedWhite: 0.97, alpha: 1.0).setFill()
    NSRect(x: 0, y: 0, width: W, height: H).fill()

    // Large preview on left
    masterImage.draw(in: NSRect(x: 40, y: 60, width: 240, height: 240))

    // App grid comparison on right (matching real macOS icon size)
    let apps: [(String, NSImage)] = [
        ("FaceTime", NSWorkspace.shared.icon(forFile: "/System/Applications/FaceTime.app")),
        ("App Store", NSWorkspace.shared.icon(forFile: "/System/Applications/App Store.app")),
        ("Logi Options+", NSWorkspace.shared.icon(forFile: "/Applications/logioptionsplus.app")),
        ("MXBatteryBar", masterImage),
        ("VS Code", NSWorkspace.shared.icon(forFile: "/Applications/Visual Studio Code.app"))
    ]

    let labelFont = NSFont.systemFont(ofSize: 13, weight: .regular)
    let labelAttrs: [NSAttributedString.Key: Any] = [
        .font: labelFont,
        .foregroundColor: NSColor(calibratedWhite: 0.15, alpha: 1.0)
    ]

    for (idx, (name, icon)) in apps.enumerated() {
        let colX = 320 + CGFloat(idx) * 110
        icon.draw(in: NSRect(x: colX, y: 145, width: 92, height: 92))
        let sz = (name as NSString).size(withAttributes: labelAttrs)
        (name as NSString).draw(at: NSPoint(x: colX + (92 - sz.width) / 2.0, y: 120), withAttributes: labelAttrs)
    }

    NSGraphicsContext.restoreGraphicsState()
    let out = prev.representation(using: .png, properties: [:])!
    try out.write(to: URL(fileURLWithPath: "/tmp/mx_icon_preview.png"))
    print("Wrote /tmp/mx_icon_preview.png")
}
