import AppKit
import CoreText
import Foundation
import MXBatteryCore

enum IconStyle: String {
    case filled
    case outline
}

struct StatusBarRenderOptions {
    let iconStyle: IconStyle
    let alwaysColorize: Bool
    let lowThreshold: Int
    let criticalThreshold: Int
}

final class StatusBarRenderer {
    private struct SymbolMetrics {
        let image: NSImage
        let inkRect: CGRect // In bottom-up points within `image.size`
    }

    private let canvasHeight: CGFloat = 22.0
    private let horizontalPadding: CGFloat = 2.0
    private let iconToTextSpacing: CGFloat = 4.0
    private let groupSpacing: CGFloat = 12.5
    private let font: NSFont

    private var symbolCache: [String: SymbolMetrics] = [:]
    private lazy var digitOpticalMetrics: (originY: CGFloat, height: CGFloat) = measureDigitOpticalMetrics()

    init() {
        // Match native macOS menu bar typography (13pt SF Pro Regular with tabular digits).
        let menuBarSize = NSFont.menuBarFont(ofSize: 0).pointSize
        self.font = NSFont.monospacedDigitSystemFont(ofSize: menuBarSize, weight: .regular)
    }

    func renderDevices(_ devices: [DeviceBattery], options: StatusBarRenderOptions) -> NSImage {
        struct PreparedItem {
            let symbol: SymbolMetrics?
            let text: String
            let textBounds: CGRect
            let tint: NSColor?
        }

        let prepared: [PreparedItem] = devices.map { device in
            let symbol = symbolMetrics(for: device.kind, style: options.iconStyle)
            let prefix = (device.isCharging == true) ? "⚡" : ""
            let text = "\(prefix)\(device.percentage)%"
            let textBounds = measureTextInkBounds(text)
            let tint = colorForPercentage(device.percentage, options: options)
            return PreparedItem(symbol: symbol, text: text, textBounds: textBounds, tint: tint)
        }

        let needsColor = prepared.contains { $0.tint != nil }

        var totalWidth = horizontalPadding * 2
        for (idx, item) in prepared.enumerated() {
            if idx > 0 { totalWidth += groupSpacing }
            if let sym = item.symbol {
                totalWidth += sym.inkRect.width + iconToTextSpacing
            }
            totalWidth += item.textBounds.width
        }
        totalWidth = ceil(totalWidth)

        let canvasSize = NSSize(width: max(totalWidth, 24), height: canvasHeight)
        let midY = canvasHeight / 2.0
        let baselineY = snapToHalfPixel(midY - (digitOpticalMetrics.originY + digitOpticalMetrics.height / 2.0))

        let image = NSImage(size: canvasSize, flipped: false) { [weak self] _ in
            guard let self, let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            ctx.setAllowsFontSmoothing(true)
            ctx.setShouldSmoothFonts(true)

            var cursorX = self.horizontalPadding

            for (idx, item) in prepared.enumerated() {
                if idx > 0 { cursorX += self.groupSpacing }
                let drawColor: NSColor = needsColor ? (item.tint ?? .labelColor) : .black

                if let sym = item.symbol {
                    let drawX = self.snapToHalfPixel(cursorX - sym.inkRect.minX)
                    let drawY = self.snapToHalfPixel(midY - sym.inkRect.midY)
                    let drawRect = NSRect(origin: NSPoint(x: drawX, y: drawY), size: sym.image.size)

                    let renderedIcon = self.tintedSymbolImage(sym.image, color: drawColor)
                    renderedIcon.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
                    cursorX += sym.inkRect.width + self.iconToTextSpacing
                }

                let textX = self.snapToHalfPixel(cursorX - item.textBounds.minX)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: self.font,
                    .foregroundColor: drawColor
                ]
                let attrStr = NSAttributedString(string: item.text, attributes: attrs)
                let line = CTLineCreateWithAttributedString(attrStr)

                ctx.saveGState()
                ctx.textMatrix = .identity
                ctx.textPosition = CGPoint(x: textX, y: baselineY)
                CTLineDraw(line, ctx)
                ctx.restoreGState()

                cursorX += item.textBounds.width
            }
            return true
        }

        image.isTemplate = !needsColor
        return image
    }

    func renderMessage(symbolName: String, text: String, tint: NSColor?) -> NSImage {
        let sym = symbolMetrics(symbolName: symbolName, pointSize: 13.0, weight: .medium)
        let textBounds = measureTextInkBounds(text)
        let hasText = !text.isEmpty

        var totalWidth = horizontalPadding * 2
        if let sym {
            totalWidth += sym.inkRect.width
            if hasText { totalWidth += iconToTextSpacing }
        }
        if hasText {
            totalWidth += textBounds.width
        }
        totalWidth = ceil(totalWidth)

        let canvasSize = NSSize(width: max(totalWidth, 24), height: canvasHeight)
        let midY = canvasHeight / 2.0
        let baselineY = snapToHalfPixel(midY - (digitOpticalMetrics.originY + digitOpticalMetrics.height / 2.0))
        let isTemplate = (tint == nil)

        let image = NSImage(size: canvasSize, flipped: false) { [weak self] _ in
            guard let self, let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let drawColor: NSColor = tint ?? .black
            var cursorX = self.horizontalPadding

            if let sym {
                let drawX = self.snapToHalfPixel(cursorX - sym.inkRect.minX)
                let drawY = self.snapToHalfPixel(midY - sym.inkRect.midY)
                let drawRect = NSRect(origin: NSPoint(x: drawX, y: drawY), size: sym.image.size)
                let renderedIcon = self.tintedSymbolImage(sym.image, color: drawColor)
                renderedIcon.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
                cursorX += sym.inkRect.width + (hasText ? self.iconToTextSpacing : 0)
            }

            if hasText {
                let textX = self.snapToHalfPixel(cursorX - textBounds.minX)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: self.font,
                    .foregroundColor: drawColor
                ]
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
                ctx.saveGState()
                ctx.textMatrix = .identity
                ctx.textPosition = CGPoint(x: textX, y: baselineY)
                CTLineDraw(line, ctx)
                ctx.restoreGState()
            }
            return true
        }

        image.isTemplate = isTemplate
        return image
    }

    // MARK: - Optical Sizing & Measurement

    private func symbolSpec(for kind: DeviceKind, style: IconStyle) -> (name: String, pointSize: CGFloat, weight: NSFont.Weight) {
        let name = (style == .filled) ? kind.filledSFSymbolName : kind.sfSymbolName
        switch kind {
        case .keyboard:
            // Wide horizontal rectangle: ~17.5 x 11.5 pt ink
            return (name, 14.0, .medium)
        case .mouse:
            // Tall vertical capsule: ~8.5 x 12.5 pt ink (0.5pt optical overshoot top/bottom)
            return (name, 11.5, .medium)
        case .trackpad:
            return (name, 12.0, .medium)
        case .other:
            return (name, 12.5, .medium)
        }
    }

    private func symbolMetrics(for kind: DeviceKind, style: IconStyle) -> SymbolMetrics? {
        let spec = symbolSpec(for: kind, style: style)
        return symbolMetrics(symbolName: spec.name, pointSize: spec.pointSize, weight: spec.weight)
    }

    private func symbolMetrics(symbolName: String, pointSize: CGFloat, weight: NSFont.Weight) -> SymbolMetrics? {
        let key = "\(symbolName)-\(pointSize)-\(weight.rawValue)"
        if let cached = symbolCache[key] {
            return cached
        }

        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg) else {
            return nil
        }

        let inkRect = measureSymbolInkRect(image)
        let metrics = SymbolMetrics(image: image, inkRect: inkRect)
        symbolCache[key] = metrics
        return metrics
    }

    private func measureSymbolInkRect(_ image: NSImage) -> CGRect {
        let scale: CGFloat = 2.0
        let pw = max(1, Int(ceil(image.size.width * scale)))
        let ph = max(1, Int(ceil(image.size.height * scale)))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pw,
            pixelsHigh: ph,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return CGRect(origin: .zero, size: image.size)
        }

        rep.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.black.set()
        image.draw(in: NSRect(origin: .zero, size: image.size), from: .zero, operation: .sourceOver, fraction: 1.0)
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.bitmapData else {
            return CGRect(origin: .zero, size: image.size)
        }

        let bytesPerRow = rep.bytesPerRow
        var minX = pw, maxX = -1, minYTop = ph, maxYTop = -1

        for y in 0..<ph {
            let row = data.advanced(by: y * bytesPerRow)
            for x in 0..<pw {
                let alpha = row[x * 4 + 3]
                if alpha > 12 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minYTop { minYTop = y }
                    if y > maxYTop { maxYTop = y }
                }
            }
        }

        guard maxX >= minX, maxYTop >= minYTop else {
            return CGRect(origin: .zero, size: image.size)
        }

        // Convert top-down pixel coordinates to bottom-up Cocoa points.
        let x = CGFloat(minX) / scale
        let width = CGFloat(maxX - minX + 1) / scale
        let yBottom = CGFloat(ph - 1 - maxYTop) / scale
        let height = CGFloat(maxYTop - minYTop + 1) / scale
        return CGRect(x: x, y: yBottom, width: width, height: height)
    }

    private func measureDigitOpticalMetrics() -> (originY: CGFloat, height: CGFloat) {
        let bounds = measureTextInkBounds("08%")
        if bounds.height > 0 {
            return (bounds.origin.y, bounds.height)
        }
        return (0, font.capHeight)
    }

    private func measureTextInkBounds(_ text: String) -> CGRect {
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            let size = (text as NSString).size(withAttributes: attrs)
            return CGRect(x: 0, y: 0, width: size.width, height: font.capHeight)
        }
        return CTLineGetImageBounds(line, ctx)
    }

    private func tintedSymbolImage(_ image: NSImage, color: NSColor) -> NSImage {
        let paletteConfig = NSImage.SymbolConfiguration(paletteColors: [color])
        if let colored = image.withSymbolConfiguration(paletteConfig) {
            return colored
        }
        return NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    private func colorForPercentage(_ percentage: Int, options: StatusBarRenderOptions) -> NSColor? {
        if percentage <= options.criticalThreshold {
            return .systemRed
        }
        if percentage <= options.lowThreshold {
            return .systemOrange
        }
        if options.alwaysColorize {
            return .systemGreen
        }
        return nil
    }

    private func snapToHalfPixel(_ value: CGFloat) -> CGFloat {
        (value * 2.0).rounded() / 2.0
    }
}
