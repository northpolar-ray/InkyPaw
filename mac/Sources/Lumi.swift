import CoreGraphics
import Foundation

extension CatRenderer {
    func drawLumi(
        _ c: CGContext, pose p: Pose, skeleton source: Skeleton, bones: Bool, loud: Double,
        focus: CGPoint?
    ) {
        var s = source
        // Keep all sixteen tail joints and their lag. Shorten in projected space
        // around the hip so the tip follows the same arc at every view angle.
        let length = 0.71 + 0.34 * p.sit
        s.tail = source.tail.map { source.hip + ($0 - source.hip) * length }
        let kitten = Lumi(c: c, s: s, p: p, focus: focus)
        shadows(c, s, p)
        // One fine light edge around the silhouette keeps black fur legible
        // over dark windows without adding a border between moving joints.
        c.saveGState()
        c.setShadow(offset: .zero, blur: 2.5, color: CGColor(gray: 1, alpha: 0.65))
        c.beginTransparencyLayer(in: kitten.bounds, auxiliaryInfo: nil)
        kitten.draw()
        c.endTransparencyLayer()
        c.restoreGState()
        accents(c, s, p, clamp01(loud))
        if bones {
            s.ears = [-1.0, 1.0].map { kitten.earBones($0) }
            joints(c, s)
        }
    }
}

// A separate silhouette for the round-eyed kitten. The target paws and all
// animation channels still come from Rig, including rolls and swat contacts.
private struct Lumi {
    let c: CGContext
    let s: Skeleton
    let p: Pose
    let focus: CGPoint?

    private let fur = 0x0a080c
    private let seam = 0x26222a
    private let iris = 0xfff7df
    private let pupil = 0x09070a
    private var width: Double { hypot(31.1 * s.reach, 28.3 * s.profile) }

    private func point(_ v: Joint) -> CGPoint { CGPoint(x: v.x, y: v.y) }

    var bounds: CGRect {
        // Limit the temporary compositing buffer to the animated body.
        var rect = CGRect(x: s.head.x - 49, y: s.head.y - 49, width: 98, height: 98)
        func include(_ q: Joint, _ r: Double) {
            rect = rect.union(CGRect(x: q.x - r, y: q.y - r, width: r * 2, height: r * 2))
        }
        include(s.hip, 18)
        include(s.chest, 18)
        for q in s.tail { include(q, 10) }
        for limb in s.limbs { for q in limb { include(q, 10) } }
        return rect.integral
    }

    func draw() {
        let depth = s.tail[s.tail.count / 2].z - s.chest.z
        let legs = s.limbs.indices.sorted { s.limbs[$0][3].z < s.limbs[$1][3].z }
        tail()
        for i in legs.prefix(2) { leg(i) }
        let spine = CGMutablePath()
        spine.move(to: point(s.hip))
        spine.addLine(to: point(s.chest))
        spine.addLine(to: point(s.head))
        stroke(spine, diameter: 28.4 + p.sit * 2)
        for i in legs.suffix(2) { leg(i) }
        head()
        // Soften depth crossings as the kitten turns. Only the lifted paw
        // comes over the cheek; the shoulder stays behind the head.
        if depth > 0 {
            c.saveGState()
            c.setAlpha(clamp01(depth / 8))
            tail()
            c.restoreGState()
        }
        for i in legs where i < 2 && p.feet[i].y > 21 {
            let limb = s.limbs[i]
            let reach = clamp01((p.feet[i].y - 21) / 16) * clamp01((limb[3].z - s.head.z + 8) / 10)
            if reach == 0 { continue }
            let paw = CGMutablePath()
            paw.move(to: point(limb[3] + (limb[1] - limb[3]) * 0.54))
            paw.addLine(to: point(limb[3]))
            c.saveGState()
            c.setAlpha(reach)
            stroke(paw, diameter: 12.7)
            c.restoreGState()
        }
    }

    private func stroke(_ path: CGPath, diameter: Double) {
        c.strokeRGB(seam, diameter + 1.5)
        c.addPath(path)
        c.strokePath()
        c.strokeRGB(fur, diameter)
        c.addPath(path)
        c.strokePath()
    }

    private func leg(_ i: Int) {
        let limb = s.limbs[i]
        let curve = CGMutablePath()
        curve.move(to: point(limb[0]))
        let knee = limb[1] * 0.7 + (limb[0] + limb[3]) * 0.15
        curve.addQuadCurve(to: point(limb[3]), control: point(knee))
        stroke(curve, diameter: i < 2 ? 12.7 : 13.2)
    }

    private func tail() {
        let path = CGMutablePath()
        path.move(to: point(s.hip))
        for i in 1..<s.tail.count {
            let mid = (s.tail[i - 1] + s.tail[i]) * 0.5
            path.addQuadCurve(to: point(mid), control: point(s.tail[i - 1]))
        }
        path.addLine(to: point(s.tail.last!))
        stroke(path, diameter: 12.5)
    }

    // The pinnae sit behind the face. Project their lateral and depth
    // coordinates independently so they overlap naturally in profile.
    private func earPoint(_ side: Double, _ lateral: Double, _ y: Double, _ depth: Double) -> CGPoint {
        let high = clamp01((-y - 4) / 24)
        let fold = high * p.ear * (1 + side * 0.14)
        let x = side * s.reach * (lateral + 3.7 * fold) - s.profile * depth
        // At a grazing angle the far ear is hidden by the crown.
        let overlap = clamp01(1 - abs(side * s.reach * 30 - s.profile * 19) / 17)
        let dy = high * (side * s.profile * 2.6 + sin(p.clock + side * 0.8) * 0.48 + overlap * 11)
        return CGPoint(x: x, y: y + dy + 5.3 * fold)
    }

    func earBones(_ side: Double) -> [Joint] {
        let ct = cos(s.theta)
        let st = sin(s.theta)
        let local = [earPoint(side, 22, -6, 11), earPoint(side, 27, -17, 15), earPoint(side, 33, -27, 21)]
        return local.map { v in
            [s.head.x + v.x * ct - v.y * st, s.head.y + v.x * st + v.y * ct, s.head.z - side * 18 * s.profile]
        }
    }

    private func ear(_ side: Double) {
        func q(_ x: Double, _ y: Double, _ depth: Double) -> CGPoint {
            earPoint(side, x, y, depth)
        }
        c.fillRGB(fur)
        c.strokeRGB(seam, 0.85)
        c.beginPath()
        c.move(to: q(7, -20, 1))
        c.addCurve(to: q(33.6, -27.4, 22), control1: q(14, -24, 6), control2: q(28, -30, 16))
        c.addCurve(to: q(24, 5, 11), control1: q(39, -25, 29), control2: q(36, -6, 29))
        c.addLine(to: q(9, -5, 1))
        c.closePath()
        c.drawPath(using: .fillStroke)
        let visible = clamp01((s.reach - side * s.profile * 0.28) * 3.5)
        guard visible > 0.001 else { return }
        c.saveGState()
        c.setAlpha(visible)
        c.fillRGB(0xe9e1b9)
        c.beginPath()
        c.move(to: q(15, -17.5, 6))
        c.addCurve(to: q(31.2, -23.4, 20), control1: q(21, -21, 10), control2: q(28, -25, 17))
        c.addCurve(to: q(28, 0, 18), control1: q(34, -22, 24), control2: q(33, -8, 26))
        c.closePath()
        c.fillPath()
        c.restoreGState()
    }

    func head() {
        c.saveGState()
        c.translateBy(x: s.head.x, y: s.head.y)
        c.rotate(by: s.theta)
        ear(-1)
        ear(1)
        let w = width
        let shape = CGMutablePath()
        shape.move(to: CGPoint(x: 0, y: -25.6))
        shape.addCurve(
            to: CGPoint(x: w, y: 1), control1: CGPoint(x: w * 0.65, y: -25.6),
            control2: CGPoint(x: w, y: -15.5))
        shape.addCurve(
            to: CGPoint(x: 0, y: 25.7), control1: CGPoint(x: w, y: 18.1),
            control2: CGPoint(x: w * 0.76, y: 25.7))
        shape.addCurve(
            to: CGPoint(x: -w, y: 1), control1: CGPoint(x: -w * 0.76, y: 25.7),
            control2: CGPoint(x: -w, y: 18.1))
        shape.addCurve(
            to: CGPoint(x: 0, y: -25.6), control1: CGPoint(x: -w, y: -15.5),
            control2: CGPoint(x: -w * 0.65, y: -25.6))
        shape.closeSubpath()
        c.addPath(shape)
        c.strokeRGB(seam, 0.95)
        c.fillRGB(fur)
        c.drawPath(using: .fillStroke)
        c.addPath(shape)
        c.clip()
        eye(-1)
        eye(1)
        if p.open > 0.02 && s.reach > 0 {
            let x = w * s.profile * 0.88
            let y = 13.7 + p.nod * 8
            c.disk(x, y, 4.8 * s.reach, p.open * 4.6, 0xb34554)
            c.disk(x, y + 2.2 * p.open, 3.1 * s.reach, p.open * 1.9, 0xffa1aa)
        }
        if p.spin > 0.01 {
            c.setAlpha(clamp01(p.spin))
            for i in 0..<9 {
                let a = Double(i) * .pi * 2 / 9
                let gray = Int(142 + 106 * cos(a - p.clock))
                c.disk(7 * s.profile + 5 * cos(a), -18 + 3.5 * sin(a), 1.6, 1.05, gray * 0x010101, a)
            }
        }
        c.restoreGState()
    }

    private func gaze() -> CGPoint {
        guard let target = focus else {
            return CGPoint(x: s.profile * 0.75 + p.look * 0.55, y: p.gaze + p.nod + p.swat * 0.56)
        }
        let dx = target.x - s.head.x
        let dy = target.y - s.head.y
        let length = max(16, hypot(dx, dy))
        // Convert the pointer or yarn direction back to face coordinates.
        let ct = cos(s.theta)
        let st = sin(s.theta)
        return CGPoint(x: (dx * ct + dy * st) / length, y: (dy * ct - dx * st) / length)
    }

    private func eye(_ side: Double) {
        let a = s.faceYaw + side * 0.566
        let facing = cos(a)
        guard facing > 0.001 else { return }
        let edge = clamp01(1 - facing / 0.39)
        let x = width * (0.85 + 0.075 * edge * edge) * sin(a)
        let y = 1.7 + 1.6 * (facing - 0.88) + 8 * p.nod + 1.5 * p.gaze
        let close = clamp01(max(p.blink, p.happy))
        let arc = 5.1 - 11.6 * clamp01(p.happy)
        let interest = focus == nil ? clamp01(p.swat + p.bounce * 0.12) : 1
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x: x, y: y)
        c.scaleBy(x: min(1, facing * 1.185) * width / 31.1, y: 1 - edge * 0.15)
        if p.stars > 0.08 {
            c.strokeRGB(iris, 1.85)
            c.beginPath()
            c.move(to: .zero)
            for i in 1...45 {
                let phase = Double(i) * 0.43 + 2 * p.clock
                let r = Double(i) * 0.239
                c.addLine(to: CGPoint(x: cos(phase) * r, y: sin(phase) * r))
            }
            c.strokePath()
            return
        }
        if close > 0.96 {
            c.strokeRGB(iris, 1.84)
            c.beginPath()
            c.move(to: CGPoint(x: -10.8, y: 0))
            c.addQuadCurve(to: CGPoint(x: 10.8, y: 0), control: CGPoint(x: 0, y: arc))
            c.strokePath()
            return
        }
        if close > 0.001 {
            // Slide both lids across the pupil; the circular pupil never gets
            // vertically stretched while blinking.
            let gap = 18.7 * (1 - close)
            let bend = close * arc
            c.beginPath()
            c.move(to: CGPoint(x: -14, y: -gap))
            c.addQuadCurve(to: CGPoint(x: 14, y: -gap), control: CGPoint(x: 0, y: bend - gap))
            c.addLine(to: CGPoint(x: 14, y: gap))
            c.addQuadCurve(to: CGPoint(x: -14, y: gap), control: CGPoint(x: 0, y: bend + gap))
            c.closePath()
            c.clip()
        }
        let dir = gaze()
        c.disk(0, 0, 12.75 + 0.42 * interest, 15.53 + 0.7 * interest, iris)
        c.disk(1.82 * dir.x, 1.65 * dir.y, 7.78 + 0.43 * interest, 10.68 + 0.55 * interest, pupil)
    }
}
