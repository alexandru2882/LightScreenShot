// Draws the app icon (original artwork, plan M9) with CoreGraphics and writes every PNG of
// the macOS AppIcon set. Motif: a camera-shutter aperture framed by four selection corners.
// Run through scripts/generate-icon.sh; it passes the output folder as the only argument.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Design constants (all on a 1024 x 1024 canvas)

enum Design {
    static let canvas: CGFloat = 1024
    /// Apple's macOS icon grid: an 824 pt body centred on the 1024 canvas.
    static let bodyInset: CGFloat = 100
    static let bodyCornerRadius: CGFloat = 185
    static let shadowBlur: CGFloat = 28
    static let shadowOffsetY: CGFloat = -12

    static let apertureOuterRadius: CGFloat = 250
    static let apertureInnerRadius: CGFloat = 92
    static let apertureBladeCount = 6
    static let apertureRotation: CGFloat = .pi / 12
    static let apertureRimWidth: CGFloat = 26
    static let bladeLineWidth: CGFloat = 14

    static let cornerInset: CGFloat = 196
    static let cornerArmLength: CGFloat = 150
    static let cornerLineWidth: CGFloat = 46
}

enum Palette {
    static let backgroundTop = rgb(0.13, 0.20, 0.42)
    static let backgroundBottom = rgb(0.05, 0.55, 0.62)
    static let shadow = rgb(0, 0, 0, alpha: 0.35)
    static let apertureFillTop = rgb(0.92, 0.96, 1.0)
    static let apertureFillBottom = rgb(0.70, 0.82, 0.92)
    static let blade = rgb(0.20, 0.33, 0.52)
    static let lensCentre = rgb(0.07, 0.10, 0.20)
    static let lensHighlight = rgb(1, 1, 1, alpha: 0.55)
    static let corner = rgb(1, 1, 1)

    static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}

/// Point sizes of the macOS AppIcon set; each ships at 1x and 2x.
let iconPointSizes = [16, 32, 128, 256, 512]

// MARK: - Drawing

func drawBody(in context: CGContext) {
    let rect = CGRect(x: 0, y: 0, width: Design.canvas, height: Design.canvas)
        .insetBy(dx: Design.bodyInset, dy: Design.bodyInset)
    let path = CGPath(roundedRect: rect, cornerWidth: Design.bodyCornerRadius,
                      cornerHeight: Design.bodyCornerRadius, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: Design.shadowOffsetY),
                      blur: Design.shadowBlur, color: Palette.shadow)
    context.addPath(path)
    context.setFillColor(Palette.backgroundBottom)
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(path)
    context.clip()
    fillVerticalGradient(in: context, rect: rect, top: Palette.backgroundTop, bottom: Palette.backgroundBottom)
    context.restoreGState()
}

func fillVerticalGradient(in context: CGContext, rect: CGRect, top: CGColor, bottom: CGColor) {
    guard let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                    colors: [top, bottom] as CFArray, locations: [0, 1]) else { return }
    context.drawLinearGradient(gradient, start: CGPoint(x: rect.midX, y: rect.maxY),
                               end: CGPoint(x: rect.midX, y: rect.minY), options: [])
}

func hexagonVertices(centre: CGPoint) -> [CGPoint] {
    (0..<Design.apertureBladeCount).map { index in
        let angle = Design.apertureRotation + CGFloat(index) * 2 * .pi / CGFloat(Design.apertureBladeCount)
        return CGPoint(x: centre.x + Design.apertureInnerRadius * cos(angle),
                       y: centre.y + Design.apertureInnerRadius * sin(angle))
    }
}

/// Where the ray from `start` along `direction` leaves the circle (centre, radius).
func rayExit(from start: CGPoint, direction: CGVector, centre: CGPoint, radius: CGFloat) -> CGPoint {
    let length = hypot(direction.dx, direction.dy)
    let unit = CGVector(dx: direction.dx / length, dy: direction.dy / length)
    let offset = CGVector(dx: start.x - centre.x, dy: start.y - centre.y)
    let projection = offset.dx * unit.dx + offset.dy * unit.dy
    let distanceSquared = offset.dx * offset.dx + offset.dy * offset.dy - radius * radius
    let travel = -projection + sqrt(projection * projection - distanceSquared)
    return CGPoint(x: start.x + unit.dx * travel, y: start.y + unit.dy * travel)
}

func drawAperture(in context: CGContext, centre: CGPoint) {
    let outer = CGRect(x: centre.x - Design.apertureOuterRadius, y: centre.y - Design.apertureOuterRadius,
                       width: 2 * Design.apertureOuterRadius, height: 2 * Design.apertureOuterRadius)
    context.saveGState()
    context.addEllipse(in: outer)
    context.clip()
    fillVerticalGradient(in: context, rect: outer, top: Palette.apertureFillTop, bottom: Palette.apertureFillBottom)
    drawBlades(in: context, centre: centre)   // clipped, so the round caps stay inside the rim
    context.restoreGState()

    drawLens(in: context, centre: centre)

    context.setStrokeColor(Palette.blade)
    context.setLineWidth(Design.apertureRimWidth)
    context.strokeEllipse(in: outer.insetBy(dx: Design.apertureRimWidth / 2, dy: Design.apertureRimWidth / 2))
}

func drawBlades(in context: CGContext, centre: CGPoint) {
    let vertices = hexagonVertices(centre: centre)
    context.setStrokeColor(Palette.blade)
    context.setLineWidth(Design.bladeLineWidth)
    context.setLineCap(.round)
    for index in vertices.indices {
        let from = vertices[index]
        let to = vertices[(index + 1) % vertices.count]
        let exit = rayExit(from: to, direction: CGVector(dx: to.x - from.x, dy: to.y - from.y),
                           centre: centre, radius: Design.apertureOuterRadius)
        context.move(to: from)
        context.addLine(to: exit)
    }
    context.strokePath()
}

func drawLens(in context: CGContext, centre: CGPoint) {
    let vertices = hexagonVertices(centre: centre)
    context.addLines(between: vertices)
    context.closePath()
    context.setFillColor(Palette.lensCentre)
    context.fillPath()

    let highlightRadius = Design.apertureInnerRadius * 0.28
    let highlightCentre = CGPoint(x: centre.x - highlightRadius, y: centre.y + highlightRadius)
    context.setFillColor(Palette.lensHighlight)
    context.fillEllipse(in: CGRect(x: highlightCentre.x - highlightRadius / 2, y: highlightCentre.y - highlightRadius / 2,
                                   width: highlightRadius, height: highlightRadius))
}

func drawSelectionCorners(in context: CGContext) {
    let low = Design.cornerInset
    let high = Design.canvas - Design.cornerInset
    let arm = Design.cornerArmLength
    let corners: [(CGPoint, CGFloat, CGFloat)] = [
        (CGPoint(x: low, y: low), 1, 1), (CGPoint(x: high, y: low), -1, 1),
        (CGPoint(x: low, y: high), 1, -1), (CGPoint(x: high, y: high), -1, -1),
    ]
    context.setStrokeColor(Palette.corner)
    context.setLineWidth(Design.cornerLineWidth)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    for (point, signX, signY) in corners {
        context.move(to: CGPoint(x: point.x + signX * arm, y: point.y))
        context.addLine(to: point)
        context.addLine(to: CGPoint(x: point.x, y: point.y + signY * arm))
    }
    context.strokePath()
}

// MARK: - Rendering and output

func renderIcon(pixels: Int) -> CGImage? {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    let scale = CGFloat(pixels) / Design.canvas
    context.scaleBy(x: scale, y: scale)
    context.interpolationQuality = .high
    context.setShouldAntialias(true)
    let centre = CGPoint(x: Design.canvas / 2, y: Design.canvas / 2)
    drawBody(in: context)
    drawAperture(in: context, centre: centre)
    drawSelectionCorners(in: context)
    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw IconError.cannotCreate(url.path) }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw IconError.cannotWrite(url.path) }
}

enum IconError: Error {
    case usage, cannotRender(Int), cannotCreate(String), cannotWrite(String)
}

func fileName(points: Int, scale: Int) -> String {
    scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@\(scale)x.png"
}

func contentsJSON() -> String {
    let entries = iconPointSizes.flatMap { points in
        [1, 2].map { scale in
            "    { \"filename\" : \"\(fileName(points: points, scale: scale))\", \"idiom\" : \"mac\", "
                + "\"scale\" : \"\(scale)x\", \"size\" : \"\(points)x\(points)\" }"
        }
    }
    return "{\n  \"images\" : [\n" + entries.joined(separator: ",\n")
        + "\n  ],\n  \"info\" : {\n    \"author\" : \"xcode\",\n    \"version\" : 1\n  }\n}\n"
}

func main() throws {
    guard CommandLine.arguments.count == 2 else { throw IconError.usage }
    let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for points in iconPointSizes {
        for scale in [1, 2] {
            let pixels = points * scale
            guard let image = renderIcon(pixels: pixels) else { throw IconError.cannotRender(pixels) }
            try writePNG(image, to: folder.appendingPathComponent(fileName(points: points, scale: scale)))
        }
    }
    try contentsJSON().write(to: folder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    print("wrote \(iconPointSizes.count * 2) icons to \(folder.path)")
}

do {
    try main()
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
