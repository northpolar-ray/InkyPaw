import AppKit

// Draw a vector app badge at each macOS icon size.
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for s in [16, 32, 128, 256, 512] {
    for factor in 1...2 {
        let n = s * factor
        let bmp = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let c = NSGraphicsContext(bitmapImageRep: bmp)!.cgContext
        c.scaleBy(x: Double(n) / 1024, y: Double(n) / 1024)
        let frame = CGPath(
            roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832), cornerWidth: 185, cornerHeight: 185,
            transform: nil)
        func color(_ r: Double, _ g: Double, _ b: Double) -> CGColor {
            CGColor(red: r, green: g, blue: b, alpha: 1)
        }
        c.saveGState()
        c.setShadow(
            offset: CGSize(width: 0, height: -17), blur: 34, color: NSColor.black.withAlphaComponent(0.28).cgColor
        )
        c.setFillColor(color(1, 0.75, 0.24))
        c.addPath(frame)
        c.fillPath()
        c.restoreGState()
        c.addPath(frame)
        c.clip()
        let grad = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [color(1, 0.89, 0.51), color(0.96, 0.62, 0.06)] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(grad, start: CGPoint(x: 390, y: 955), end: CGPoint(x: 570, y: 62), options: [])
        c.translateBy(x: 497, y: 485)
        c.rotate(by: 0.14)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        let path = CGMutablePath()
        path.move(to: p(-260, 295))
        path.addQuadCurve(to: p(-202, 320), control: p(-264, 359))
        path.addLine(to: p(-22, 156))
        path.addQuadCurve(to: p(65, 163), control: p(21, 165))
        path.addLine(to: p(211, 263))
        path.addQuadCurve(to: p(256, 238), control: p(262, 293))
        path.addLine(to: p(237, 0))
        path.addCurve(to: p(153, -184), control1: p(245, -89), control2: p(211, -148))
        path.addCurve(to: p(242, -221), control1: p(177, -221), control2: p(201, -253))
        path.addCurve(to: p(298, -258), control1: p(277, -189), control2: p(324, -217))
        path.addCurve(to: p(52, -220), control1: p(250, -331), control2: p(134, -315))
        path.addCurve(to: p(-254, -30), control1: p(-124, -247), control2: p(-252, -200))
        path.closeSubpath()
        c.setShadow(
            offset: CGSize(width: 0, height: -11), blur: 24, color: NSColor.black.withAlphaComponent(0.18).cgColor
        )
        c.addPath(path)
        c.setStrokeColor(color(1, 0.993, 0.945))
        c.setLineWidth(49)
        c.setLineJoin(.round)
        c.setFillColor(color(0.048, 0.041, 0.046))
        c.drawPath(using: .fillStroke)
        c.setShadow(offset: .zero, blur: 0, color: nil)
        c.setStrokeColor(color(1, 0.78, 0.16))
        c.setLineWidth(20)
        for x in [-107.0, 84] { c.strokeEllipse(in: CGRect(x: x - 47, y: -58, width: 94, height: 98)) }
        let name = "icon_\(s)x\(s)" + (factor == 2 ? "@2x" : "") + ".png"
        try bmp.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
