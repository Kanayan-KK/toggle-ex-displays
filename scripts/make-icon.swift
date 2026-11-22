import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// アイコンの描画に使う色をRGBA（赤・緑・青・不透明度）の値から作成します。
func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
}

/// 角の丸い四角形のパスを作成します。
func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// 外部ディスプレイの形（画面・脚・台座）を描きます。
func drawMonitor(_ context: CGContext, screen: CGRect, fill: CGColor, stroke: CGColor) {
    let lineWidth: CGFloat = 22
    context.setLineWidth(lineWidth)
    context.setStrokeColor(stroke)
    context.setFillColor(fill)
    context.addPath(roundedRect(screen, 26))
    context.drawPath(using: .fillStroke)
    let neck = CGRect(x: screen.midX - 16, y: screen.minY - 70, width: 32, height: 70)
    context.setFillColor(stroke)
    context.fill(neck)
    context.addPath(roundedRect(CGRect(x: screen.midX - 80, y: screen.minY - 92, width: 160, height: 28), 14))
    context.fillPath()
}

/// 1024ピクセル四方のアイコン画像を描画します。
func drawIcon(size: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(size) / 1024
    context.scaleBy(x: scale, y: scale)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 30, color: color(0, 0, 0, 0.35))
    context.addPath(roundedRect(body, 185))
    context.setFillColor(color(0.1, 0.14, 0.3))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(roundedRect(body, 185))
    context.clip()
    let gradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
        colors: [color(0.16, 0.24, 0.62), color(0.09, 0.62, 0.72)] as CFArray,
        locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 924), end: CGPoint(x: 1024, y: 100), options: [])
    context.restoreGState()

    let white = color(1, 1, 1)
    let dim = color(1, 1, 1, 0.45)
    drawMonitor(context, screen: CGRect(x: 170, y: 520, width: 300, height: 200), fill: color(1, 1, 1, 0.12), stroke: dim)
    drawMonitor(context, screen: CGRect(x: 554, y: 520, width: 300, height: 200), fill: color(1, 1, 1, 0.12), stroke: dim)

    context.setLineWidth(22)
    context.setStrokeColor(white)
    context.setFillColor(color(0.08, 0.16, 0.36))
    let laptop = CGRect(x: 342, y: 250, width: 340, height: 210)
    context.addPath(roundedRect(laptop, 22))
    context.drawPath(using: .fillStroke)
    context.setFillColor(white)
    context.addPath(roundedRect(CGRect(x: 282, y: 196, width: 460, height: 34), 17))
    context.fillPath()

    let center = CGPoint(x: laptop.midX, y: laptop.midY)
    context.setLineCap(.round)
    context.setLineWidth(20)
    context.addArc(center: center, radius: 52, startAngle: .pi * 0.5 + 0.7, endAngle: .pi * 0.5 - 0.7, clockwise: false)
    context.strokePath()
    context.move(to: CGPoint(x: center.x, y: center.y + 18))
    context.addLine(to: CGPoint(x: center.x, y: center.y + 70))
    context.strokePath()

    return context.makeImage()!
}

/// 画像をPNG形式で書き出します。
func writePNG(_ image: CGImage, to url: URL) {
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("\(url.path) を書き出せません。") }
}

let iconset = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    writePNG(drawIcon(size: base), to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    writePNG(drawIcon(size: base * 2), to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
