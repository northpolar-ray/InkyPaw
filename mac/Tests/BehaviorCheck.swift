import Foundation

@main private enum BehaviorCheck {
    static func test(_ hz: Int) {
        let motion = Motion()
        let screen = CGRect(x: -1400, y: -300, width: 1400, height: 900)
        let dt = 1 / Double(hz)
        let scale = 0.82
        var now = 100.0
        var target = CGPoint(x: -1100, y: 180)
        motion.reset(at: target, time: now)
        func frame(toy: Bool = false, pressed: Bool = false) -> PetFrame {
            now += dt
            return motion.frame(
                time: now, target: target, region: screen, scale: scale, pressed: pressed, toy: toy)
        }
        var f = frame()
        for _ in 0..<(2 * hz) { f = frame() }
        precondition(f.clip == "sit")
        let seat = f.origin
        let head = Rig.solve(f.pose, yaw: f.yaw).head
        let cx = seat.x + head.x * scale
        target.y = seat.y - head.y * scale
        var look = [Double]()
        var rubbed = false
        for i in 0..<(2 * hz) {
            target.x = cx + scale * 22 * cos(8 * dt * Double(i))
            f = frame()
            precondition(hypot(f.origin.x - seat.x, f.origin.y - seat.y) < 0.5)
            look.append(f.pose.look)
            rubbed = rubbed || (f.clip == "pet" && f.pose.happy > 0.97 && f.pose.love > 0.97)
        }
        precondition(rubbed && look.max()! - look.min()! > 0.13)
        for _ in 0..<(hz * 2) { f = frame() }
        precondition(f.clip == "sit" && f.pose.love < 0.01, "bad exit \(f.clip) \(hz)")
        target.x += 600
        var peak = 0.0
        var landed = false
        for _ in 0..<hz {
            f = frame()
            if f.clip == "pounce" {
                peak = max(peak, f.pose.bounce)
                if peak > 14 && f.pose.impact > 0.2 { landed = true }
                let s = Rig.solve(f.pose, yaw: f.yaw)
                precondition(s.ears.flatMap { $0 }.allSatisfy { $0.y > -135 })
            }
        }
        precondition(landed && f.clip != "pounce")
        for action in ["left", "meow", "roll"] {
            motion.trigger("pounce", at: now)
            for _ in 0..<(hz / 5) { f = frame() }
            precondition(f.clip == "pounce")
            motion.trigger(action, at: now)
            f = frame()
            precondition(f.clip == action)
        }
        motion.trigger("pet", at: now)
        for _ in 0..<(hz / 3) { f = frame() }
        precondition(f.clip == "pet" && f.pose.love > 0.90)
        target.x += 75
        f = frame(toy: true)
        precondition(f.clip != "pet")
        for key in ["left", "both"] {
            for _ in 0..<(hz / 3) { f = frame(toy: true) }
            let yaw = f.yaw
            motion.trigger(key, at: now)
            let trigger = key == "left" ? 0.139 : 0.172
            for _ in 0..<Int(ceil(trigger * Double(hz))) { f = frame(toy: true) }
            let s = Rig.solve(f.pose, yaw: f.yaw)
            let contact = key == "both" ? (s.limbs[0][3] + s.limbs[1][3]) / 2 : s.limbs[0][3]
            let error = hypot(
                target.x - f.origin.x - contact.x * scale, target.y - f.origin.y + contact.y * scale)
            precondition(
                error < 3 && abs(nearest(f.yaw - yaw)) < 0.12,
                "paw mismatch \(error) \(hz) diff \(nearest(f.yaw-yaw))")
            for _ in 0..<hz { f = frame(toy: true) }
        }
        var stride = Stride()
        var prior = stride.advance(dt: dt, speed: 125, dragging: false)
        for i in 0..<(hz * 4) {
            let speed = 425 - 360 * cos(Double(i) * dt * 3)
            let p = stride.advance(dt: dt, speed: speed, dragging: false)
            for j in p.feet.indices {
                let delta = p.feet[j] - prior.feet[j]
                precondition(hypot(delta.y, delta.z) * Double(hz) < 640, "stride discontinuity")
                precondition(p.feet[j].y >= 5)
            }
            prior = p
        }
    }
    static func main() {
        for hz in [60, 120] {
            test(hz)
            print(
                "PASS", hz, "Hz step continuity, watch, pet, pounce, interrupt, paw contact")
        }
    }
}
