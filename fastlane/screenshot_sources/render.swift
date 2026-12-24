// Renders the App Store screenshots: a caption and the app in a device frame on
// a gradient that continues from one screenshot to the next.
//
// Usage: swift render.swift <sources folder> <locale> <output folder>
//
// <sources>/<locale>/captions.json holds one entry per screenshot, in order.
// The captures next to it are named <number>_iPhone.png and <number>_iPad.png.
// Every PNG already in the output folder is replaced.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct Caption: Decodable {
    let headline: [String]
    let subtitle: String?
}

struct RenderError: Error, CustomStringConvertible {
    let description: String
}

/// The layout of one device. All lengths are pixels of the final image, and y
/// grows downwards.
struct Device {
    enum Kind: String { case iPhone, iPad }

    let kind: Kind
    let canvas: CGSize
    /// Baselines of the headline lines and of the subtitle.
    let headlineBaselines: [CGFloat]
    let headlineSize: CGFloat
    let subtitleBaseline: CGFloat
    let subtitleSize: CGFloat
    let subtitleTracking: CGFloat
    /// The metal edge and the bezel surround the screen.
    let frameTop: CGFloat
    let screenWidth: CGFloat
    let screenRadius: CGFloat
    let edge: CGFloat
    let bezel: CGFloat
    /// How far down the first screenshot the gradient starts, and how much
    /// higher it starts on the last one.
    let gradientStart: CGFloat
    let gradientRise: CGFloat

    var screen: CGRect {
        CGRect(
            x: (canvas.width - screenWidth) / 2,
            y: frameTop + edge + bezel,
            width: screenWidth,
            height: (screenWidth * canvas.height / canvas.width).rounded()
        )
    }

    var frame: CGRect { screen.insetBy(dx: -(edge + bezel), dy: -(edge + bezel)) }

    /// The outline of the screen, grown outwards by `distance`.
    func outline(_ distance: CGFloat) -> CGPath {
        RoundedRectangle(cornerRadius: screenRadius + distance, style: .continuous)
            .path(in: screen.insetBy(dx: -distance, dy: -distance)).cgPath
    }

    static let all = [
        Device(
            kind: .iPhone, canvas: CGSize(width: 1320, height: 2868),
            headlineBaselines: [284, 420], headlineSize: 114.4,
            subtitleBaseline: 584, subtitleSize: 55.3, subtitleTracking: 1,
            frameTop: 666, screenWidth: 940, screenRadius: 132, edge: 12, bezel: 26,
            gradientStart: 1335, gradientRise: 1220
        ),
        // The frame runs off the bottom edge.
        Device(
            kind: .iPad, canvas: CGSize(width: 2064, height: 2752),
            headlineBaselines: [217, 405], headlineSize: 158.2,
            subtitleBaseline: 560, subtitleSize: 70.5, subtitleTracking: 1,
            frameTop: 636, screenWidth: 1572, screenRadius: 42, edge: 8, bezel: 58,
            gradientStart: 1543, gradientRise: 1865
        )
    ]
}

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    let channel = { (shift: UInt32) in CGFloat((hex >> shift) & 0xFF) / 255 }
    return CGColor(colorSpace: sRGB, components: [channel(16), channel(8), channel(0), alpha])!
}

func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))!
}

let gradientColors = gradient([(0, color(0xB04422)), (1, color(0xE2D0BD))])
let textColor = color(0xFFF2E4)

func loadFont(_ url: URL, size: CGFloat) throws -> CTFont {
    guard let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first else {
        throw RenderError(description: "Can't load the font \(url.path)")
    }
    return CTFontCreateWithFontDescriptor(descriptor, size, nil)
}

func loadCapture(_ url: URL, size: CGSize) throws -> CGImage {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw RenderError(description: "Can't read the capture \(url.path)")
    }
    guard image.width == Int(size.width), image.height == Int(size.height) else {
        throw RenderError(description: "\(url.path) is \(image.width)x\(image.height), not \(Int(size.width))x\(Int(size.height))")
    }
    return image
}

struct Renderer {
    let device: Device
    let context: CGContext

    init(device: Device) {
        self.device = device
        // No alpha channel: App Store Connect rejects screenshots that have one.
        context = CGContext(
            data: nil, width: Int(device.canvas.width), height: Int(device.canvas.height),
            bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        context.interpolationQuality = .high
        context.translateBy(x: 0, y: device.canvas.height)
        context.scaleBy(x: 1, y: -1)
    }

    func render(caption: Caption, capture: CGImage, index: Int, count: Int, headlineFont: CTFont, subtitleFont: CTFont) throws -> CGImage {
        drawBackground(index: index, count: count)
        for (line, baseline) in zip(caption.headline, device.headlineBaselines) {
            try drawText(line, font: headlineFont, tracking: 0, baseline: baseline)
        }
        if let subtitle = caption.subtitle {
            try drawText(subtitle, font: subtitleFont, tracking: device.subtitleTracking, baseline: device.subtitleBaseline)
        }
        switch device.kind {
        case .iPhone: drawPhoneFrame()
        case .iPad: drawPadFrame()
        }
        drawScreen(capture)
        if device.kind == .iPhone { drawDynamicIsland() }
        return context.makeImage()!
    }

    /// One tilted gradient spans the whole row of screenshots.
    private func drawBackground(index: Int, count: Int) {
        let size = device.canvas
        let slope = device.gradientRise / (size.width * CGFloat(max(count - 1, 1)))
        let start = CGPoint(x: -size.width * CGFloat(index), y: device.gradientStart)
        // The gradient ends in the bottom right corner of the last screenshot.
        let length = size.height - device.gradientStart + slope * size.width * CGFloat(count)
        let scale = length / (1 + slope * slope)
        context.drawLinearGradient(
            gradientColors, start: start,
            end: CGPoint(x: start.x + scale * slope, y: start.y + scale),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    private func drawText(_ text: String, font: CTFont, tracking: CGFloat, baseline: CGFloat) throws {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .init(kCTFontAttributeName as String): font,
            .init(kCTForegroundColorAttributeName as String): textColor,
            .init(kCTKernAttributeName as String): tracking
        ]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard ink.width <= device.canvas.width * 0.92 else {
            throw RenderError(description: "\"\(text)\" is too wide for \(device.kind.rawValue)")
        }
        context.saveGState()
        context.translateBy(x: device.canvas.width / 2 - ink.midX, y: baseline)
        context.scaleBy(x: 1, y: -1)
        context.textPosition = .zero
        CTLineDraw(line, context)
        context.restoreGState()
    }

    private func drawScreen(_ capture: CGImage) {
        let screen = device.screen
        context.saveGState()
        context.addPath(device.outline(0))
        context.clip()
        context.translateBy(x: screen.minX, y: screen.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(capture, in: CGRect(origin: .zero, size: screen.size))
        context.restoreGState()
    }

    private func fill(_ path: CGPath, _ fillColor: CGColor) {
        context.addPath(path)
        context.setFillColor(fillColor)
        context.fillPath()
    }

    private func fill(_ path: CGPath, _ colors: CGGradient, from start: CGPoint, to end: CGPoint) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.drawLinearGradient(colors, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }

    private func capsule(_ rect: CGRect) -> CGPath {
        let radius = min(rect.width, rect.height) / 2
        return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    private func circle(x: CGFloat, y: CGFloat, radius: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius), transform: nil)
    }

    /// A side button that sticks out of the frame; `top` and `height` are
    /// fractions of the frame height.
    private func drawButton(right: Bool, top: CGFloat, height: CGFloat) {
        let frame = device.frame
        let rect = CGRect(
            x: right ? frame.maxX - 5 : frame.minX - 3, y: frame.minY + top * frame.height,
            width: 8, height: height * frame.height
        )
        fill(capsule(rect), color(0x6E6D69))
        fill(capsule(rect.insetBy(dx: 1, dy: 1)), color(0xDCDCDA))
    }

    private func drawPhoneFrame() {
        drawButton(right: false, top: 0.185, height: 0.033)
        drawButton(right: false, top: 0.252, height: 0.065)
        drawButton(right: false, top: 0.341, height: 0.065)
        drawButton(right: true, top: 0.301, height: 0.106)

        // The polished edge: thin bands from the outside in.
        let bands: [(CGFloat, UInt32)] = [
            (0, 0x45443F), (2.5, 0xF5F5F3), (5, 0x72716D), (8, 0xD2D2CF), (10, 0x4A4946), (12, 0x000000)
        ]
        for (inset, band) in bands {
            fill(device.outline(device.edge + device.bezel - inset), color(band))
        }
        // The earpiece.
        let frame = device.frame
        fill(capsule(CGRect(x: frame.midX - 92, y: frame.minY + 13, width: 184, height: 5)), color(0x2A2A2A))
    }

    private func drawPadFrame() {
        let frame = device.frame
        drawButton(right: true, top: 0.058, height: 0.027)
        drawButton(right: true, top: 0.094, height: 0.027)

        let left = CGPoint(x: frame.minX, y: frame.minY), right = CGPoint(x: frame.maxX, y: frame.minY)
        let edge = device.outline(device.bezel + device.edge)
        fill(edge, gradient([(0, color(0xEEEEEE)), (0.4, color(0xC4C4C4)), (0.7, color(0x7C7C7C)), (1, color(0xB4B4B4))]), from: left, to: right)

        let bezel = device.outline(device.bezel)
        fill(bezel, gradient([(0, color(0x606060)), (0.35, color(0x555555)), (0.72, color(0x141414)), (1, color(0x363636))]), from: left, to: right)
        // The left side gets darker towards the bottom.
        context.saveGState()
        context.clip(to: CGRect(x: frame.minX, y: frame.minY, width: device.edge + device.bezel, height: frame.height))
        fill(bezel, gradient([(0.2, color(0x000000, alpha: 0)), (1, color(0x000000, alpha: 0.75))]), from: left, to: CGPoint(x: frame.minX, y: device.canvas.height))
        context.restoreGState()

        // The camera and sensors on the right side.
        let x = device.screen.maxX + device.bezel / 2
        let middle = device.screen.midY
        fill(capsule(CGRect(x: x - 13, y: middle - 128, width: 26, height: 54)), color(0x060606))
        fill(circle(x: x, y: middle - 32, radius: 11), color(0x060606))
        fill(circle(x: x, y: middle - 32, radius: 4), color(0x1B2350))
        fill(circle(x: x, y: middle + 104, radius: 3), color(0x5A5A5A))
        fill(circle(x: x, y: middle + 156, radius: 13), color(0x060606))
    }

    /// Covers the plain black island in the capture, which a simulator draws at
    /// this place, and adds the sensor and the camera.
    private func drawDynamicIsland() {
        let screen = device.screen
        let scale = screen.width / device.canvas.width
        let island = CGRect(x: screen.minX + 471 * scale, y: screen.minY + 41 * scale, width: 378 * scale, height: 112 * scale)
        fill(capsule(island), color(0x000000))
        let sensor = CGRect(x: island.minX + 0.09 * island.width, y: island.midY - 0.28 * island.height, width: 0.49 * island.width, height: 0.56 * island.height)
        fill(capsule(sensor), color(0x0A0A0A))

        let x = island.maxX - island.height / 2 - 3, y = island.midY
        fill(circle(x: x, y: y, radius: 22), color(0x08060A))
        fill(circle(x: x, y: y, radius: 12), color(0x101C48))
        fill(circle(x: x, y: y, radius: 6), color(0x05060F))
        fill(circle(x: x, y: y - 4, radius: 3), color(0x5A55A8))
        fill(circle(x: x, y: y + 5, radius: 2.5), color(0x1F5A86))
    }
}

func pngData(_ image: CGImage) throws -> Data {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
        throw RenderError(description: "Can't create a PNG file")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw RenderError(description: "Can't write a PNG file") }
    return data as Data
}

func renderAll(sources: URL, locale: String, output: URL) throws {
    let captures = sources.appendingPathComponent(locale)
    let fonts = sources.appendingPathComponent("fonts")
    let captions = try JSONDecoder().decode([Caption].self, from: Data(contentsOf: captures.appendingPathComponent("captions.json")))

    var images: [(name: String, data: Data)] = []
    for device in Device.all {
        let headlineFont = try loadFont(fonts.appendingPathComponent("Poppins-Medium.ttf"), size: device.headlineSize)
        let subtitleFont = try loadFont(fonts.appendingPathComponent("Poppins-Light.ttf"), size: device.subtitleSize)
        for (index, caption) in captions.enumerated() {
            let number = index + 1, name = device.kind.rawValue
            guard caption.headline.count == device.headlineBaselines.count else {
                throw RenderError(description: "Caption \(number) needs \(device.headlineBaselines.count) headline lines")
            }
            let capture = try loadCapture(captures.appendingPathComponent("\(number)_\(name).png"), size: device.canvas)
            let image = try Renderer(device: device).render(
                caption: caption, capture: capture, index: index, count: captions.count,
                headlineFont: headlineFont, subtitleFont: subtitleFont
            )
            images.append(("\(number)_\(name)_\(number).png", try pngData(image)))
        }
    }

    // Everything rendered, so the old screenshots can go.
    let files = FileManager.default
    try files.createDirectory(at: output, withIntermediateDirectories: true)
    for old in try files.contentsOfDirectory(at: output, includingPropertiesForKeys: nil) where old.pathExtension == "png" {
        try files.removeItem(at: old)
    }
    for image in images {
        try image.data.write(to: output.appendingPathComponent(image.name))
        print("Rendered \(image.name)")
    }
}

let arguments = CommandLine.arguments
guard arguments.count == 4 else {
    FileHandle.standardError.write(Data("Usage: swift render.swift <sources folder> <locale> <output folder>\n".utf8))
    exit(64)
}
do {
    try renderAll(sources: URL(fileURLWithPath: arguments[1]), locale: arguments[2], output: URL(fileURLWithPath: arguments[3]))
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
