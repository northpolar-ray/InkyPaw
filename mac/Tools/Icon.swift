import AppKit

// Draw the Lumi badge independently at every macOS icon resolution.
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ rgb: Int, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

func drawBadge(_ c: CGContext, pixels: Int) {
    let scale = CGFloat(pixels) / 1024
    c.translateBy(x: 0, y: CGFloat(pixels))
    c.scaleBy(x: scale, y: -scale)
    let frame = CGPath(
        roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832),
        cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.saveGState()
    c.setShadow(
        offset: CGSize(width: 0, height: -14 * scale), blur: 28 * scale, color: color(0x321a00, alpha: 0.27))
    c.addPath(frame)
    c.setFillColor(color(0xf7b529))
    c.fillPath()
    c.restoreGState()
    c.addPath(frame)
    c.clip()
    let gradient = CGGradient(
        colorsSpace: rgb, colors: [color(0xffe897), color(0xffc440), color(0xf69b13)] as CFArray,
        locations: [0, 0.61, 1])!
    c.drawLinearGradient(gradient, start: p(394, 65), end: p(595, 955), options: [])
    c.addPath(frame)
    c.setLineWidth(6)
    c.setStrokeColor(color(0xffffff, alpha: 0.3))
    c.strokePath()
    c.translateBy(x: 520, y: 529)
    c.rotate(by: -0.115)
    c.scaleBy(x: 9, y: 9)
    let cat = CGMutablePath()
    cat.move(to: p(0, -25.6))
    cat.addQuadCurve(to: p(13.2, -23.7), control: p(7, -25.7))
    cat.addCurve(to: p(33.6, -27.4), control1: p(20, -26.5), control2: p(29, -30))
    cat.addCurve(to: p(31, 2), control1: p(39, -24.6), control2: p(36.4, -8.7))
    cat.addCurve(to: p(0, 25.7), control1: p(30.6, 18.1), control2: p(23.6, 25.7))
    cat.addCurve(to: p(-31, 2), control1: p(-23.6, 25.7), control2: p(-30.6, 18.1))
    cat.addCurve(to: p(-33.6, -27.4), control1: p(-36.4, -8.7), control2: p(-39, -24.6))
    cat.addCurve(to: p(-13.2, -23.7), control1: p(-29, -30), control2: p(-20, -26.5))
    cat.addQuadCurve(to: p(0, -25.6), control: p(-7, -25.7))
    cat.closeSubpath()
    c.saveGState()
    c.setShadow(
        offset: CGSize(width: 0, height: -14 * scale), blur: 21 * scale, color: color(0x542500, alpha: 0.28))
    c.setStrokeColor(color(0xfffdf5))
    c.setLineWidth(5.9)
    c.setLineJoin(.round)
    c.setFillColor(color(0xfffdf5))
    c.addPath(cat)
    c.drawPath(using: .fillStroke)
    c.restoreGState()
    c.addPath(cat)
    c.clip()
    let fur = CGGradient(
        colorsSpace: rgb, colors: [color(0x211c25), color(0x0b080d)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(
        fur, start: p(-3, -30), end: p(7, 17), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    for side in [-1.0, 1.0] {
        c.saveGState()
        c.scaleBy(x: side, y: 1)
        c.setFillColor(color(0xf2dda1))
        c.move(to: p(19.6, -20.65))
        c.addCurve(to: p(31.4, -23.2), control1: p(23.7, -22.65), control2: p(29.1, -24.9))
        c.addCurve(to: p(30.5, -9.3), control1: p(33.2, -22), control2: p(32.45, -14.6))
        c.addQuadCurve(to: p(19.6, -20.65), control: p(26.8, -17.25))
        c.fillPath()
        c.restoreGState()
        let cx = 14.3 * side
        c.setFillColor(color(0xfff7df))
        c.fillEllipse(in: CGRect(x: cx - 13.1, y: -14.5, width: 26.2, height: 32.4))
        c.setFillColor(color(0x0c090e))
        c.fillEllipse(in: CGRect(x: cx - 7, y: -8.6, width: 16.4, height: 22.6))
    }
}

for s in [16, 32, 128, 256, 512] {
    for factor in 1...2 {
        let n = s * factor
        let bmp = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        drawBadge(NSGraphicsContext(bitmapImageRep: bmp)!.cgContext, pixels: n)
        let name = "icon_\(s)x\(s)" + (factor == 2 ? "@2x" : "") + ".png"
        try bmp.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
