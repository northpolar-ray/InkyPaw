import CoreGraphics
import CoreText
import Foundation

typealias Joint = SIMD3<Double>
private typealias Vertex = SIMD2<Double>

@inline(__always) private func point(_ x: Double, _ y: Double) -> CGPoint {
    CGPoint(x: x, y: y)
}
@inline(__always) private func lerp(_ a: Joint, _ b: Joint, _ t: Double) -> Joint {
    a + (b - a) * t
}
@inline(__always) func clamp01(_ x: Double) -> Double {
    max(0.0, min(1.0, x))
}

// A projected limb contributes tapered discs to the same field as the head,
// torso and tail. Marching the union avoids a sticker seam at each joint.
final class Skin {
    private static let n = 288
    private static let mid = Double(n / 2)
    private static let links: [[Int]] = [
        [], [0, 3], [1, 0], [1, 3], [2, 1], [0, 1, 2, 3], [2, 0], [2, 3],
        [3, 2], [0, 2], [1, 2, 3, 0], [1, 2], [3, 1], [0, 1], [3, 0], [],
    ]
    // Cell edges ordered top, right, bottom, left. The low bit selects vertical.
    private static let offsets = [0, 3, 2 * n, 1]
    private var field = [Float](repeating: -1000, count: n * n)
    private var edges = [Int32](repeating: 0, count: n * n * 2)
    private var active = [Int]()
    private var loop = [Vertex]()
    private var scratch = [Vertex]()
    private var x0 = n, y0 = n, x1 = 0, y1 = 0

    init() {
        active.reserveCapacity(1024)
        loop.reserveCapacity(1024)
        scratch.reserveCapacity(1024)
    }

    func clear() {
        if x0 <= x1 && y0 <= y1 {
            let l = x0
            let width = x1 - x0 + 1
            let rows = y0...y1
            field.withUnsafeMutableBufferPointer { buf in
                for row in rows {
                    buf.baseAddress!.advanced(by: row * Self.n + l).update(repeating: -1000, count: width)
                }
            }
        }
        x0 = Self.n
        y0 = Self.n
        x1 = 0
        y1 = 0
        active.removeAll(keepingCapacity: true)
    }

    func blob(_ center: Joint, _ r: Double, _ h: Double) {
        let x = center.x + Self.mid
        let y = center.y + Self.mid
        let left = max(1, Int(floor(x - r - 2)))
        let right = min(Self.n - 2, Int(ceil(x + r + 2)))
        let top = max(1, Int(floor(y - h - 2)))
        let bottom = min(Self.n - 2, Int(ceil(y + h + 2)))
        guard left <= right, top <= bottom else { return }
        x0 = min(left, x0)
        y0 = min(top, y0)
        x1 = max(right, x1)
        y1 = max(bottom, y1)
        let r2 = r * r
        let aspect = r2 / (h * h)
        let scale = 0.5 / r
        field.withUnsafeMutableBufferPointer { buffer in
            let data = buffer.baseAddress!
            for j in top...bottom {
                let row = data.advanced(by: j * Self.n)
                let dy = Double(j) - y
                let v = r2 - dy * dy * aspect
                for i in left...right {
                    let dx = Double(i) - x
                    row[i] = max(row[i], Float((v - dx * dx) * scale))
                }
            }
        }
    }

    func tube(_ a: Joint, _ b: Joint, _ start: Double, _ end: Double) {
        let step = min(2.6, min(start, end) * 0.58)
        let count = max(1, Int(ceil(hypot(b.x - a.x, b.y - a.y) / step)))
        for i in 0...count {
            let t = Double(i) / Double(count)
            let r = start + (end - start) * t
            blob(lerp(a, b, t), r, r)
        }
    }

    private func connectEdges() {
        let n = Self.n
        for row in y0..<y1 {
            for i in (row * n + x0)..<(row * n + x1) {
                var mask = field[i] > 0 ? 1 : 0
                if field[i + 1] > 0 { mask |= 2 }
                if field[i + n + 1] > 0 { mask |= 4 }
                if field[i + n] > 0 { mask |= 8 }
                if mask == 0 || mask == 15 { continue }
                let sides = Self.links[mask]
                var j = 0
                while j < sides.count {
                    let edge = 2 * i + Self.offsets[sides[j]]
                    edges[edge] = Int32(2 * i + Self.offsets[sides[j + 1]])
                    active.append(edge)
                    j += 2
                }
            }
        }
    }

    func contour() -> CGPath {
        connectEdges()
        let path = CGMutablePath()
        for seed in active where edges[seed] != 0 {
            loop.removeAll(keepingCapacity: true)
            var edge = seed
            while edges[edge] != 0 {
                let i = edge >> 1
                let vertical = edge & 1 == 1
                let a = Double(field[i])
                let b = Double(field[i + (vertical ? Self.n : 1)])
                let f = a / (a - b)
                let x = Double(i % Self.n) - Self.mid + (vertical ? 0 : f)
                let y = Double(i / Self.n) - Self.mid + (vertical ? f : 0)
                loop.append(Vertex(x, y))
                let next = Int(edges[edge])
                edges[edge] = 0
                edge = next
            }
            let count = loop.count
            guard count >= 8 else { continue }
            // Three circular five-tap filters preserve small details while
            // rounding the elbows. Buffers retain their capacity across draws.
            for _ in 0..<3 {
                scratch.removeAll(keepingCapacity: true)
                var a = loop[count - 2]
                var b = loop[count - 1]
                var c = loop[0]
                var d = loop[1]
                for j in 0..<count {
                    let e = loop[j + 2 < count ? j + 2 : j + 2 - count]
                    let sum = a + e + (b + d) * 2 + c * 3
                    scratch.append(sum / 9)
                    a = b
                    b = c
                    c = d
                    d = e
                }
                swap(&loop, &scratch)
            }
            var q = (loop[0] + loop[count - 1]) * 0.5
            path.move(to: point(q.x, q.y))
            for i in 0..<count {
                let v = loop[i]
                q = (v + loop[i + 1 == count ? 0 : i + 1]) * 0.5
                path.addQuadCurve(to: point(q.x, q.y), control: point(v.x, v.y))
            }
            path.closeSubpath()
        }
        return path
    }

    func outline(_ s: Skeleton, _ p: Pose) -> CGPath {
        clear()
        tube(s.hip, s.chest, 16, 14.3)
        tube(s.chest, s.head, 14.2 + 3 * p.sit, 12 + 3 * p.sit)
        if p.sit > 0.02 {
            let base = s.project([0, 9, 12])
            tube(base, s.hip, 16 * p.sit, 18.3 * p.sit)
            tube(base, s.chest, 16.6 * p.sit, 17 * p.sit)
            blob(s.project([0, 26, 0]), 21 * p.sit, 24 * p.sit)
            blob(s.project([0, 14, -4]), 24 * p.sit, 16 * p.sit)
        }
        for (i, leg) in s.limbs.enumerated() {
            let knee = i < 2 ? 6.5 : 8
            tube(leg[0], leg[1], i < 2 ? 7.9 : 10.5, knee)
            tube(leg[1], leg[2], knee, 6.15)
            tube(leg[2], leg[3], 6.15, 6.35)
        }
        for i in 1..<s.tail.count {
            let r = 4.65 - 0.17 * Double(i)
            tube(s.tail[i - 1], s.tail[i], r + 0.17, r)
        }
        blob(s.head, s.width, 19.8)
        for ear in s.ears {
            tube(ear[0], ear[1], 10.4, 6.7)
            tube(ear[1], ear[2], 6.7, 1.6)
        }
        return contour()
    }
}

extension CGContext {
    func fillRGB(_ color: Int) {
        setFillColor(
            red: Double(color >> 16) / 255, green: Double((color >> 8) & 255) / 255,
            blue: Double(color & 255) / 255, alpha: 1)
    }
    func strokeRGB(_ color: Int, _ width: Double) {
        setStrokeColor(
            red: Double(color >> 16) / 255, green: Double((color >> 8) & 255) / 255,
            blue: Double(color & 255) / 255, alpha: 1)
        setLineWidth(width)
    }
    func disk(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: Int, _ angle: Double = 0) {
        fillRGB(color)
        if angle == 0 {
            fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
        } else {
            saveGState()
            translateBy(x: x, y: y)
            rotate(by: angle)
            fillEllipse(in: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry))
            restoreGState()
        }
    }
    func leaf(
        _ x: Double, _ y: Double, _ dx: Double, _ dy: Double, _ width: Double,
        _ color: Int, _ bow: Double = 0
    ) {
        let len = max(0.0001, hypot(dx, dy))
        let ux = -dy / len
        let uy = dx / len
        let cx = x + dx * 0.5
        let cy = y + dy * 0.5
        fillRGB(color)
        beginPath()
        move(to: point(x, y))
        addQuadCurve(to: point(x + dx, y + dy), control: point(cx + ux * (bow + width), cy + uy * (bow + width)))
        addQuadCurve(to: point(x, y), control: point(cx + ux * (bow - width), cy + uy * (bow - width)))
        fillPath()
    }
}

enum CatStyle: String, CaseIterable {
    case lumi, classic

    var name: String { self == .lumi ? "Lumi" : "墨团" }
    var title: String { self == .lumi ? "Lumi · 圆眼黑猫" : "墨团 · 经典黑猫" }

    static func selected(in defaults: UserDefaults) -> CatStyle {
        defaults.string(forKey: "catStyle").flatMap(CatStyle.init(rawValue:)) ?? .lumi
    }

    func save(in defaults: UserDefaults) { defaults.set(rawValue, forKey: "catStyle") }
}

final class CatRenderer {
    private lazy var skin = Skin()
    private let shadeGradient = CGGradient(
        colorSpace: CGColorSpaceCreateDeviceGray(),
        colorComponents: [0, 1, 0, 0], locations: [0, 1], count: 2)!
    // Cached outlines are independent of screen scale and have no font fallback
    // to colour emoji. Their local coordinates use the Core Text y-up axis.
    private let lettering: [CGPath]

    init() {
        let font = CTFontCreateWithName("AvenirNext-Bold" as CFString, 15, nil)
        lettering = "MEOW!Z".utf16.map { value in
            var ch = value
            var glyph: CGGlyph = 0
            CTFontGetGlyphsForCharacters(font, &ch, &glyph, 1)
            return CTFontCreatePathForGlyph(font, glyph, nil) ?? CGMutablePath()
        }
    }

    func draw(
        _ context: CGContext, pose p: Pose, skeleton s: Skeleton,
        style: CatStyle, bones: Bool, loud: Double, focus: CGPoint? = nil
    ) {
        let c = context
        c.saveGState()
        defer { c.restoreGState() }
        c.setLineJoin(.round)
        c.setLineCap(.round)
        if style == .lumi {
            drawLumi(c, pose: p, skeleton: s, bones: bones, loud: loud, focus: focus)
            return
        }
        shadows(c, s, p)
        let silhouette = skin.outline(s, p)
        let fur = 0x060606
        c.strokeRGB(0xf7f7f4, 6.05)
        c.addPath(silhouette)
        c.strokePath()
        c.fillRGB(fur)
        c.addPath(silhouette)
        c.fillPath()
        c.saveGState()
        c.addPath(silhouette)
        c.clip()
        markings(c, s, p, fur)
        face(c, s, p)
        c.restoreGState()
        accents(c, s, p, clamp01(loud))
        if bones { joints(c, s) }
    }

    func shadows(_ c: CGContext, _ s: Skeleton, _ p: Pose) {
        func shade(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ opacity: Double) {
            guard opacity > 0.001 else { return }
            c.saveGState()
            c.translateBy(x: x, y: y)
            c.scaleBy(x: w, y: h)
            c.setAlpha(opacity)
            c.drawRadialGradient(
                shadeGradient, startCenter: .zero, startRadius: 0,
                endCenter: .zero, endRadius: 1, options: [])
            c.restoreGState()
        }
        let se = sin(0.38)
        let ce = cos(0.38)
        shade(0, 0, 39 + abs(sin(s.yaw)) * 14, 12, 0.135 - p.bounce * 0.004)
        for leg in s.limbs {
            let a = leg[3]
            let y = se * (a.z * ce + a.y * se)
            shade(a.x, y, 13, 5, 0.13 * clamp01(1 - (y - a.y - 5) / 15))
        }
        for i in stride(from: 2, to: s.tail.count, by: 2) {
            let a = s.tail[i]
            shade(a.x, se * (a.z * ce + a.y * se), 10, 3, 0.038)
        }
    }

    private func markings(_ c: CGContext, _ s: Skeleton, _ p: Pose, _ fur: Int) {
        let rim = 0x414141
        let sideView = sin(s.yaw)
        let facing = cos(s.yaw)
        for (j, leg) in s.limbs.enumerated() {
            guard leg[0].z >= (j < 2 ? s.chest : s.hip).z - 1.5 else { continue }
            if j > 1 && (p.sit > 0.6 || facing > 0.83) { continue }
            let b = leg[1]
            let d = leg[3]
            let shift = sideView == 0 ? 0.5 : sideView * (j < 2 ? -5.0 : 5.0)
            c.leaf(b.x + shift, b.y - 5, d.x - b.x, d.y - b.y + 4, 0.75, rim, shift * 0.62)
        }
        if p.sit > 0.5 {
            let a = s.limbs[0][3]
            c.leaf(a.x - 5, a.y - 19, 1, 20, 0.8, rim, -1.6)
        }
        let head = s.head
        if head.z >= s.chest.z - 3 {
            c.disk(head.x, head.y, s.width - 0.6, 19.2, fur)
            let side = s.profile > 0 ? -1.0 : 1.0
            if hypot(head.x - s.chest.x, head.y - s.chest.y) > 12 && p.sit < 0.72 && abs(s.profile) > 0.18 {
                c.leaf(
                    head.x + side * (s.width - 0.8), head.y + 3, -side * s.width * 0.68, 15, 1.05, rim, -side * 7)
            }
        }
    }

    private func face(_ c: CGContext, _ s: Skeleton, _ p: Pose) {
        c.saveGState()
        c.translateBy(x: s.head.x, y: s.head.y)
        c.rotate(by: s.theta)
        let profile = s.profile
        let reach = s.reach
        let width = s.width
        let eye = 0xedb935
        let dark = 0x060606
        let offset = p.nod * 16
        if abs(profile) > 0.66 {
            let dir = profile > 0 ? 1.0 : -1.0
            c.leaf(-dir * 10, -17, dir * 6, -12, 0.8, 0x383838, -dir * 2)
        }
        for k in [-1.0, 1.0] {
            let a = s.faceYaw + k * 0.441
            let vis = cos(a)
            if vis < -0.09 { continue }
            let x = width * 0.862 * sin(a)
            let y = 1 + vis * 4.3 + offset + p.gaze * 2.6
            let height = 5.58 * (1 - clamp01(p.blink + p.happy))
            c.saveGState()
            c.translateBy(x: x, y: y)
            c.rotate(by: 0.13 * sin(a))
            c.scaleBy(x: max(0.1, min(1, vis * 1.06 + 0.08)), y: 1)
            if p.stars > 0.08 {
                c.strokeRGB(eye, 1.15)
                c.beginPath()
                c.move(to: .zero)
                for i in 1..<39 {
                    let phase = Double(i) * 0.43 + p.clock * 2
                    let radius = Double(i) * 0.14
                    c.addLine(to: point(cos(phase) * radius, sin(phase) * radius))
                }
                c.strokePath()
            } else if height < 1.3 {
                c.strokeRGB(eye, 1.55)
                c.beginPath()
                c.move(to: point(-4.9, 0.2))
                c.addQuadCurve(to: point(4.9, 0.2), control: point(0, p.happy > 0.5 ? -6.2 : 4.6))
                c.strokePath()
            } else {
                c.disk(0, 0, 5.8, height, eye)
                let dilate = clamp01(0.6 * p.swat + 0.8 * p.love + p.bounce / 28)
                c.disk(0, 0, 4.12 + 0.6 * dilate, max(0.05, height - 1.56 + 0.6 * dilate), dark)
            }
            c.restoreGState()
        }
        if p.open > 0.02 && reach > 0 {
            let x = profile * width * 0.86
            let y = 12.9 + offset
            c.disk(x, y, 5.2 * reach, 4.5 * p.open, 0x9b2430)
            c.disk(x, y + 2.4 * p.open, 3.1 * reach, 1.73 * p.open, 0xff8493)
            for k in [-1.0, 1.0] {
                c.disk(x + k * 2.4 * reach, y - 2.45 * p.open, 0.72, p.open, 0xfff7ef)
            }
        }
        if p.spin > 0.01 {
            c.saveGState()
            c.setAlpha(clamp01(p.spin))
            let a = profile * 7
            let b = -8.4 + offset * 0.45
            let tau = 2 * Double.pi
            for i in 0..<9 {
                let u = Double(i) / 9
                let phase = u * tau
                let fraction = u - p.clock / tau
                let br = Int((62 + 193 * (fraction - floor(fraction))).rounded())
                c.disk(a + 6.8 * cos(phase), b + 4.8 * sin(phase), 2.34, 1.27, br * 0x010101, phase)
            }
            c.restoreGState()
        }
        c.restoreGState()
    }

    func joints(_ c: CGContext, _ s: Skeleton) {
        func link(_ points: [Joint], _ color: Int) {
            c.beginPath()
            c.strokeRGB(color, 1.12)
            c.move(to: point(points[0].x, points[0].y))
            for q in points.dropFirst() { c.addLine(to: point(q.x, q.y)) }
            c.strokePath()
            for q in points {
                c.disk(q.x, q.y, 1.35, 1.35, color)
                c.disk(q.x, q.y, 0.92, 0.92, 0xffffff)
            }
        }
        link([s.head, lerp(s.head, s.chest, 0.55), s.chest, lerp(s.chest, s.hip, 0.5), s.hip], 0xeca816)
        for ear in s.ears { link([s.head] + ear, 0x36d693) }
        for (i, leg) in s.limbs.enumerated() { link(leg, i % 2 == 0 ? 0x20b9ee : 0xfc325c) }
        link([s.hip] + s.tail, 0x9554f9)
    }

    private func letter(_ c: CGContext, _ index: Int, x: Double, y: Double, angle: Double = 0, size: Double = 15)
    {
        let path = lettering[index]
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.rotate(by: angle)
        c.scaleBy(x: size / 15, y: -size / 15)
        c.translateBy(x: -path.boundingBoxOfPath.midX, y: 0)
        c.addPath(path)
        c.fillPath()
        c.restoreGState()
    }

    private func bubble(_ c: CGContext, _ s: Skeleton, _ p: Pose, _ loud: Double) {
        c.saveGState()
        c.translateBy(x: s.head.x + 17 * s.profile, y: s.head.y - 65)
        let k = (0.65 + 0.35 * loud) * p.message
        c.scaleBy(x: k, y: k)
        c.rotate(by: -0.055 + 0.045 * sin(6 * p.clock))
        c.strokeRGB(0x131313, 1.6)
        c.fillRGB(0xffffff)
        c.beginPath()
        c.move(to: point(-37, -1))
        c.addCurve(to: point(36, -3), control1: point(-36, -17), control2: point(34, -17))
        c.addCurve(to: point(-36, 4), control1: point(42, 16), control2: point(-30, 17))
        c.closePath()
        c.drawPath(using: .fillStroke)
        for i in [0.0, 1.0] {
            let x = -s.profile * (12 + i * 5)
            let y = 17 + i * 6
            let rx = 3.7 - 1.5 * i
            let ry = 2.15 - i * 0.72
            c.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
            c.drawPath(using: .fillStroke)
        }
        c.fillRGB(0x090909)
        for (i, x) in [-23.0, -10, 1, 15, 26].enumerated() {
            letter(c, i, x: x, y: 5.5, angle: 0.09 * sin(Double(i) * 4 + p.clock))
        }
        c.restoreGState()
    }

    func accents(
        _ c: CGContext, _ s: Skeleton, _ p: Pose, _ loud: Double
    ) {
        if p.impact > 0.02 {
            c.saveGState()
            c.setAlpha(clamp01(p.impact * 0.84))
            for leg in s.limbs.prefix(2) where leg[3].y >= 3 {
                for j in 0..<8 {
                    let a = Double(j) * Double.pi / 4
                    let r = 13 + 6 * (1 - p.impact)
                    c.disk(leg[3].x + cos(a) * r, leg[3].y + 5 + sin(a) * r * 0.36, 2.2, 1.2, 0xaaa9a5, a)
                }
            }
            c.restoreGState()
        }
        if p.message > 0.02 { bubble(c, s, p, loud) }
        guard p.z > 0.01 || p.love > 0.01 || p.stars > 0.01 else { return }
        c.saveGState()
        let sleep = p.z > 0.01
        let love = p.love > 0.01
        let strength = sleep ? p.z : (love ? p.love : p.stars)
        let tau = 2 * Double.pi
        for j in 0..<3 {
            let u = p.clock / tau + Double(j) / 3
            let t = u - floor(u)
            c.setAlpha(clamp01(strength * sin(Double.pi * t)))
            if sleep {
                c.fillRGB(0x313131)
                letter(c, 5, x: s.head.x + 19 + sin(t * 9) * 4, y: s.head.y - 28 - 32 * t, size: 9 + 8 * t)
                continue
            }
            let x = s.head.x + cos(p.clock + Double(j) * tau / 3) * 26
            let y = s.head.y - (love ? 35 + 38 * t : 23 + 10 * t)
            let k = 11 + t * 6
            c.saveGState()
            c.translateBy(x: x, y: y)
            c.scaleBy(x: k, y: k)
            c.beginPath()
            if love {
                c.fillRGB(0xe3ac3c)
                c.move(to: point(0, 0))
                c.addCurve(to: point(0, -0.61), control1: point(-0.83, -0.67), control2: point(-0.24, -0.98))
                c.addCurve(to: point(0, 0), control1: point(0.24, -0.98), control2: point(0.83, -0.67))
            } else {
                c.fillRGB(0xf1b119)
                c.move(to: point(0, -0.82))
                c.addQuadCurve(to: point(0.42, -0.4), control: point(0.06, -0.46))
                c.addQuadCurve(to: point(0, 0.02), control: point(0.06, -0.34))
                c.addQuadCurve(to: point(-0.42, -0.4), control: point(-0.06, -0.34))
                c.addQuadCurve(to: point(0, -0.82), control: point(-0.06, -0.46))
            }
            c.closePath()
            c.fillPath()
            c.restoreGState()
        }
        if love {
            c.strokeRGB(0x808080, 0.9)
            c.setAlpha(clamp01(p.love * 0.75))
            for a in [0.0, Double.pi] {
                for i in [0.0, 1.0] {
                    c.beginPath()
                    c.addArc(
                        center: point(s.chest.x, s.chest.y), radius: 29 + i * 4 + sin(p.clock * 8),
                        startAngle: a - 0.4, endAngle: a + 0.4, clockwise: false)
                    c.strokePath()
                }
            }
        }
        c.restoreGState()
    }
}
