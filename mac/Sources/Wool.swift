import AppKit
import simd

// An orthographic disk sampled in the rolling yarn's local coordinates.
// Color and strand relief travel with the thread. Key light stays above-left.
enum WoolColor: Int, CaseIterable {
    case berry, honey, lagoon, iris
    var name: String { ["莓果粉", "蜂蜜金", "薄荷青", "鸢尾紫"][rawValue] }
    var colors: [Int] {
        switch self {
        case .berry: return [0x801f40, 0xc5355d, 0xf4607c, 0xffa295, 0xffe1c8]
        case .honey: return [0x8e4218, 0xcf741c, 0xf9ad33, 0xffda77, 0xffefbf]
        case .lagoon: return [0x105462, 0x198a91, 0x41beb7, 0x87e4cd, 0xd5ffea]
        case .iris: return [0x462b76, 0x7253ac, 0x9c7ce4, 0xd6affb, 0xfde4ff]
        }
    }
    func color(_ i: Int, alpha: CGFloat = 1) -> CGColor {
        let a = colors[i]
        return CGColor(
            red: Double(a >> 16) / 255, green: Double((a >> 8) & 255) / 255, blue: Double(a & 255) / 255,
            alpha: alpha)
    }
}
enum Wool {
    typealias V = SIMD3<Double>
    private static let tables: [[UInt32]] = WoolColor.allCases.map { color in
        let stops = color.colors.map { v in V(Double(v >> 16), Double(v >> 8 & 255), Double(v & 255)) }
        return (0..<1024).map { i in
            let ix = i / 256
            let mix = Double(i % 256) / 255
            let rgb = stops[ix] + (stops[ix + 1] - stops[ix]) * mix
            return UInt32(rgb.x) | UInt32(rgb.y) << 8 | UInt32(rgb.z) << 16 | 0xff00_0000
        }
    }
    // Each family is a band of parallel turns with its own lay and pitch.
    private struct Wrap {
        let n: V, arc: V, side: V, phase: Double, pitch: Double, count: Double, depth: Double
        init(_ axis: V, _ center: Double, _ width: Double, _ strands: Int, _ depth: Double) {
            n = simd_normalize(axis)
            arc = simd_normalize(simd_cross(n, V(0.23, 0.04, 1)))
            side = simd_cross(arc, n)
            phase = center
            pitch = 1 / width
            count = Double(strands) * 0.5
            self.depth = depth
        }
    }
    private static let windings = [
        Wrap(V(-0.55, 0.76, -0.34), 0.04, 0.193, 4, 0.035),
        Wrap(V(0.88, 0.41, 0.23), 0.022, 0.184, 5, 0.01),
        Wrap(V(0.2, 0.91, 0.58), -0.06, 0.18, 6, -0.018),
        Wrap(V(-0.92, 0.22, 0.61), 0.1, 0.184, 6, -0.035),
        Wrap(V(0.84, 0.17, -0.36), 0, 0.19, 14, -0.08),
    ]
    @inline(__always) private static func thread(_ p: V, _ light: V, _ diffuse: Double, _ z: Double) -> Double {
        var contact = 0.0
        for w in windings {
            let h = simd_dot(p, w.n)
            let along = simd_dot(p, w.arc)
            let uv = (h - w.phase) * w.pitch + 0.19 * along * along
            let gap = abs(uv) - w.count
            if gap >= 0 {
                if gap < 0.55 { contact = max(contact, 0.18 * (1 - gap / 0.55)) }
                continue
            }
            let lane = uv + w.count
            let f = (lane - floor(lane)) * 2 - 1
            let crown = sqrt(max(0, 1 - f * f))
            let normalLight = (simd_dot(light, w.n) - h * diffuse) / sqrt(max(0.05, 1 - h * h))
            let twist = atan2(along, simd_dot(p, w.side)) * 63 + lane * 4.7
            let fibre = 0.025 * cos(twist) + 0.012 * sin(twist * 2 + f * 6)
            let ridge = 0.095 * f * normalLight + 0.034 * sin(f * 5.0 - 0.5)
            let shade = 0.52 + diffuse * 0.27 + w.depth + 0.04 * z
            let valley = 0.40 * (1 - crown) + max(0, abs(f) - 0.83) * 0.65
            let tint = 0.022 * sin(floor(lane) * 2.9)
            let relief = (ridge - valley + fibre) * min(1, 0.2 + z * 1.6)
            return shade + relief + tint - contact
        }
        return 0.3
    }
    static func image(_ orientation: simd_quatd, color: WoolColor, pixels: Int = 112) -> CGImage {
        let m = simd_double3x3(orientation.inverse)
        let worldLight = simd_normalize(V(-0.48, -0.72, 0.62))
        let light = m * worldLight
        let lut = tables[color.rawValue]
        var bytes = Data(count: pixels * pixels * 4)
        bytes.withUnsafeMutableBytes { raw in
            let out = raw.bindMemory(to: UInt32.self)
            let factor = 2.0 / Double(pixels)
            for j in 0..<pixels {
                let y = (Double(j) + 0.5) * factor - 1
                for i in 0..<pixels {
                    let x = (Double(i) + 0.5) * factor - 1
                    let d = 1 - x * x - y * y
                    if d < -0.05 { continue }
                    let z = sqrt(max(0, d))
                    let norm = V(x, y, z)
                    let s = thread(m * norm, light, simd_dot(worldLight, norm), z)
                    out[j * pixels + i] = lut[max(0, min(1023, Int(s * 1023)))]
                }
            }
        }
        return CGImage(
            width: pixels, height: pixels, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: pixels * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: true,
            intent: .defaultIntent)!
    }
    static func draw(_ c: CGContext, texture: CGImage, held: Bool, press: Double = 0) {
        let squash = press + (held ? 0.07 : 0)
        let w = 19.5 * (1 + 0.6 * squash)
        let h = 19.5 * (1 - squash)
        let cy = (held ? -1.45 : 0) + 19 * squash
        c.saveGState()
        let box = CGRect(x: -w, y: cy - h, width: 2 * w, height: 2 * h)
        c.setShadow(offset: CGSize(width: 0, height: -1), blur: 2.4, color: CGColor(gray: 0.06, alpha: 0.23))
        c.setFillColor(CGColor(red: 1, green: 0.992, blue: 0.96, alpha: 1))
        c.fillEllipse(in: box.insetBy(dx: -1.65, dy: -1.65))
        c.setShadow(offset: .zero, blur: 0, color: nil)
        c.addEllipse(in: box)
        c.clip()
        c.translateBy(x: 0, y: cy)
        c.scaleBy(x: 1, y: -1)
        c.interpolationQuality = .high
        c.draw(texture, in: CGRect(x: -w, y: -h, width: w * 2, height: h * 2))
        c.restoreGState()
    }
}

// The loose end follows the last few centimeters of travel. It lives on a
// click-through layer underneath the ball, leaving the 48pt mouse target intact.
struct YarnThread {
    typealias Point = SIMD2<Double>
    private(set) var points = [Point]()
    private var speeds = [Point]()
    private var old = CGPoint.zero
    private var side = 1.0
    private var still = 0.0
    var busy: Bool { still < 0.84 }
    private static let rest: [Point] = [
        Point(4, 10), Point(7, 14), Point(10, 18), Point(14, 20.5), Point(19, 21.5),
        Point(24, 21), Point(28, 18.5), Point(31.5, 15), Point(33, 11),
        Point(32, 8), Point(28, 7.7), Point(25.5, 10.5), Point(25.5, 15),
        Point(28, 19), Point(32, 22), Point(37, 23), Point(42, 22), Point(46, 19), Point(50, 18),
    ]
    mutating func reset(_ p: CGPoint, toward: Double = 1) {
        side = toward
        points = Self.rest.map { Point($0.x * side, $0.y) }
        speeds = points.map { _ in .zero }
        old = p
        still = 1
    }
    mutating func update(at position: CGPoint, dt: Double, bounds: CGRect) {
        let delta = Point(position.x - old.x, old.y - position.y)
        if points.isEmpty || simd_length(delta) > 105 {
            reset(position, toward: position.x > bounds.maxX - 66 ? -1 : 1)
            return
        }
        old = position
        if simd_length(delta) > 0.05 { still = 0 }
        if position.x > bounds.maxX - 57 {
            side = -1
        } else if position.x < bounds.minX + 57 {
            side = 1
        } else if abs(delta.x) > 1.6 {
            side = delta.x > 0 ? -1 : 1
        }
        if !busy { return }
        still += dt
        let steps = max(1, Int(ceil(dt * 135)))
        let h = dt / Double(steps)
        for _ in 0..<steps {
            let last = points
            for j in points.indices {
                let rest = Self.rest[j]
                let target = Point(rest.x * side, rest.y)
                let pull = 38 - 22 * Double(j) / Double(points.count)
                let d = points[j] - target
                speeds[j] += (-d * (pull * pull) - speeds[j] * (1.58 * pull)) * h
                points[j] += speeds[j] * h - delta / Double(steps)
            }
            let anchor = Point(4 * side, 10)
            for _ in 0..<5 {
                points[0] = anchor
                for j in 1..<points.count {
                    let v = points[j] - points[j - 1]
                    let factor = 1 - simd_length(Self.rest[j] - Self.rest[j - 1]) / max(0.001, simd_length(v))
                    let correction = v * min(1, max(-0.04, factor))
                    if j > 1 { points[j - 1] += correction * 0.40 }
                    points[j] -= correction * (j > 1 ? 0.60 : 1.0)
                }
            }
            for j in points.indices {
                let p = points[j]
                let length = simd_length(p)
                if length > 60 { points[j] *= 60 / length }
                let u = (points[j] - last[j] + delta / Double(steps)) / max(h, 0.0001)
                speeds[j] = u * min(1, 600 / max(0.1, simd_length(u)))
            }
        }
        if !busy { reset(position, toward: side) }
    }
    func draw(_ c: CGContext, color: WoolColor, held: Bool, press: Double) {
        c.saveGState()
        let shadow = CGColor(gray: 0.05, alpha: held ? 0.035 : 0.067)
        c.setFillColor(shadow)
        for k in 0..<4 {
            let a = Double(k) * 0.96
            let w = 16.0 - a * 2 + press * 6
            c.fillEllipse(in: CGRect(x: 1 - w, y: 16 + a, width: 2 * w, height: 9 - 2 * a))
        }
        guard let first = points.first else {
            c.restoreGState()
            return
        }
        let thread = CGMutablePath()
        thread.move(to: CGPoint(x: first.x, y: first.y))
        for j in 1..<points.count {
            let a = points[j]
            let b = points[min(j + 1, points.count - 1)]
            thread.addQuadCurve(
                to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: CGPoint(x: a.x, y: a.y))
        }
        c.setLineCap(.round)
        c.setLineJoin(.round)
        func stroke(_ width: Double, _ ink: CGColor) {
            c.setLineWidth(width)
            c.setStrokeColor(ink)
            c.addPath(thread)
            c.strokePath()
        }
        c.setShadow(offset: CGSize(width: 0, height: -0.8), blur: 1.3, color: CGColor(gray: 0.07, alpha: 0.24))
        stroke(4.55, CGColor(red: 1, green: 0.992, blue: 0.96, alpha: 1))
        c.setShadow(offset: .zero, blur: 0, color: nil)
        stroke(2.65, color.color(1))
        c.translateBy(x: -0.12, y: -0.31)
        stroke(2.05, color.color(2))
        c.translateBy(x: 0, y: -0.27)
        stroke(0.82, color.color(3))
        c.setLineDash(phase: 0, lengths: [0.55, 1.53])
        stroke(0.65, color.color(4, alpha: 0.64))
        c.restoreGState()
    }
}

final class ThreadView: NSView {
    var thread = YarnThread()
    var color = WoolColor.berry
    var held = false, press = 0.0
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.clear(bounds)
        c.saveGState()
        c.translateBy(x: bounds.midX, y: bounds.midY)
        thread.draw(c, color: color, held: held, press: press)
        c.restoreGState()
    }
}
