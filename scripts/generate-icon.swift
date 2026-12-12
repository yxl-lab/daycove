import AppKit
import Foundation

struct IconVariant {
    let filename: String
    let pixels: Int
}

let variants: [IconVariant] = [
    .init(filename: "icon_16x16.png", pixels: 16),
    .init(filename: "icon_16x16@2x.png", pixels: 32),
    .init(filename: "icon_32x32.png", pixels: 32),
    .init(filename: "icon_32x32@2x.png", pixels: 64),
    .init(filename: "icon_128x128.png", pixels: 128),
    .init(filename: "icon_128x128@2x.png", pixels: 256),
    .init(filename: "icon_256x256.png", pixels: 256),
    .init(filename: "icon_256x256@2x.png", pixels: 512),
    .init(filename: "icon_512x512.png", pixels: 512),
    .init(filename: "icon_512x512@2x.png", pixels: 1024),
]

// ICNS stores several PNG payloads under four-byte size identifiers. This
// avoids depending on iconutil's iconset conversion, which fails on some
// Command Line Tools installations even for a complete ten-size iconset.
let icnsVariants: [(type: String, pixels: Int)] = [
    ("ic11", 32),   // 16 pt at 2x
    ("ic12", 64),   // 32 pt at 2x
    ("ic07", 128),
    ("ic13", 256),  // 128 pt at 2x
    ("ic08", 256),
    ("ic14", 512),  // 256 pt at 2x
    ("ic09", 512),
    ("ic10", 1024),
]

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha)
}

func drawIcon(pixels: Int) throws -> Data {
    guard let bitmap = NSBitmapImageRep(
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
    ), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw NSError(domain: "XiYuIcon", code: 1)
    }

    let side = CGFloat(pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    graphics.imageInterpolation = .high
    graphics.shouldAntialias = true
    defer { NSGraphicsContext.restoreGraphicsState() }

    // The transparent corners keep the artwork distinct at every Dock and Finder size.
    let inset = side * 0.035
    let tile = NSRect(x: inset, y: inset, width: side - 2 * inset, height: side - 2 * inset)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: side * 0.225, yRadius: side * 0.225)
    color(18, 52, 62).setFill()
    tilePath.fill()

    // A warm, quiet sun above the island.
    let sun = NSRect(x: side * 0.623, y: side * 0.595, width: side * 0.188, height: side * 0.188)
    color(255, 197, 146).setFill()
    NSBezierPath(ovalIn: sun).fill()

    // Two smooth layers form a small island and the water around it.
    let island = NSBezierPath()
    island.move(to: NSPoint(x: side * 0.16, y: side * 0.405))
    island.curve(to: NSPoint(x: side * 0.87, y: side * 0.405),
                 controlPoint1: NSPoint(x: side * 0.36, y: side * 0.68),
                 controlPoint2: NSPoint(x: side * 0.64, y: side * 0.69))
    island.curve(to: NSPoint(x: side * 0.16, y: side * 0.405),
                 controlPoint1: NSPoint(x: side * 0.67, y: side * 0.34),
                 controlPoint2: NSPoint(x: side * 0.35, y: side * 0.34))
    island.close()
    color(133, 220, 194).setFill()
    island.fill()

    let frontWave = NSBezierPath()
    frontWave.move(to: NSPoint(x: side * 0.13, y: side * 0.325))
    frontWave.curve(to: NSPoint(x: side * 0.87, y: side * 0.325),
                    controlPoint1: NSPoint(x: side * 0.36, y: side * 0.43),
                    controlPoint2: NSPoint(x: side * 0.62, y: side * 0.225))
    frontWave.line(to: NSPoint(x: side * 0.87, y: side * 0.23))
    frontWave.curve(to: NSPoint(x: side * 0.13, y: side * 0.23),
                    controlPoint1: NSPoint(x: side * 0.64, y: side * 0.15),
                    controlPoint2: NSPoint(x: side * 0.34, y: side * 0.32))
    frontWave.close()
    color(89, 171, 168).setFill()
    frontWave.fill()

    graphics.flushGraphics()
    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "XiYuIcon", code: 2)
    }
    return data
}

func bigEndianBytes(_ value: Int) -> [UInt8] {
    let number = UInt32(value)
    return [
        UInt8((number >> 24) & 0xff),
        UInt8((number >> 16) & 0xff),
        UInt8((number >> 8) & 0xff),
        UInt8(number & 0xff),
    ]
}

guard CommandLine.arguments.count == 3 else {
    fputs("用法：swift generate-icon.swift <输出.iconset目录> <输出.icns文件>\n", stderr)
    exit(2)
}

do {
    let iconset = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let icnsFile = URL(fileURLWithPath: CommandLine.arguments[2])
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
    var imageData: [Int: Data] = [:]
    for variant in variants {
        let png = try imageData[variant.pixels] ?? drawIcon(pixels: variant.pixels)
        imageData[variant.pixels] = png
        try png.write(to: iconset.appendingPathComponent(variant.filename))
    }

    var chunks = Data()
    for variant in icnsVariants {
        guard let png = imageData[variant.pixels], let type = variant.type.data(using: .ascii) else {
            throw NSError(domain: "XiYuIcon", code: 3)
        }
        chunks.append(type)
        chunks.append(contentsOf: bigEndianBytes(png.count + 8))
        chunks.append(png)
    }
    var icns = Data("icns".utf8)
    icns.append(contentsOf: bigEndianBytes(chunks.count + 8))
    icns.append(chunks)
    try icns.write(to: icnsFile)
} catch {
    fputs("图标生成失败：\(error)\n", stderr)
    exit(1)
}
