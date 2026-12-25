import AppKit
import simd

@main enum WoolCheck {
    static func checkMotion(_ hz: Int) {
        let dt = 1.0 / Double(hz)
        var ball = YarnPhysics()
        var end = YarnThread()
        let center = CGPoint(x: 420, y: 270)
        let area = CGRect(x: 0, y: 0, width: 1024, height: 640)
        ball.place(center)
        end.reset(center)
        let original = ball.spin
        ball.begin(center, time: 0)
        ball.move(CGPoint(x: 420, y: 310), time: dt)
        precondition(abs(simd_dot(original.vector, ball.spin.vector)) < 0.85)
        ball.move(center, time: dt * 2)
        precondition(abs(simd_dot(original.vector, ball.spin.vector)) > 0.999999)
        for i in 3...hz * 3 {
            let t = Double(i) * dt
            let p = CGPoint(x: 420 + 300 * cos(6 * t), y: 270 + 220 * sin(9 * t))
            ball.move(p, time: t)
            end.update(at: p, dt: dt, bounds: area)
            for u in end.points { precondition(simd_length(u) < 60.1) }
            precondition(abs(simd_length(ball.spin.vector) - 1) < 0.00001)
        }
        ball.release(time: 3, bounds: area)
        var compressed = false
        for i in 1...hz * 5 {
            _ = ball.tick(dt, time: 3 + Double(i) * dt, bounds: area, pet: ball.position)
            end.update(at: ball.position, dt: dt, bounds: area)
            precondition(abs(ball.compression) < 0.15)
            if ball.compression > 0.06 { compressed = true }
        }
        precondition(!ball.active && !end.busy && compressed && abs(ball.compression) < 0.001)
        ball.begin(ball.position, time: 11)
        ball.move(CGPoint(x: -50, y: 950), time: 11.3)
        ball.release(time: 12, bounds: area)
        precondition(ball.position.x == 24 && ball.position.y == area.maxY - 24 && !ball.active)
        print(
            "PASS", hz,
            "Hz vertical roll, reversible orientation, thread bounds, impact recovery and stationary placement")
    }

    static func preview() throws {
        let width = 1200
        let height = 310
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        let c = ctx.cgContext
        c.setFillColor(CGColor(red: 0.986, green: 0.966, blue: 0.933, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: width, height: height))
        var end = YarnThread()
        end.reset(.zero)
        for (j, col) in WoolColor.allCases.enumerated() {
            let x = 150.0 + 300 * Double(j)
            c.saveGState()
            c.translateBy(x: x - 37, y: 188)
            c.scaleBy(x: 3.65, y: -3.65)
            end.draw(c, color: col, held: false, press: 0)
            let q = simd_quatd(
                angle: [0, 0.42, -0.27, 0.73][j], axis: simd_normalize(SIMD3<Double>(1, 0.4, 0.21)))
            Wool.draw(c, texture: Wool.image(q, color: col, pixels: 288), held: false)
            c.restoreGState()
            let string = col.name as NSString
            let ink = NSColor(srgbRed: 0.22, green: 0.18, blue: 0.16, alpha: 1)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 26, weight: .semibold), .foregroundColor: ink,
            ]
            let w = string.size(withAttributes: attrs).width
            string.draw(at: CGPoint(x: x - w / 2, y: 24), withAttributes: attrs)
        }
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/wool.png"))
    }
    static func main() throws {
        for hz in [60, 120] { checkMotion(hz) }
        if CommandLine.arguments.contains("--preview") { try preview() }
    }
}
