// On the tick when a rolling ball receives the impulse, project the striking
// paw (or both paws' midpoint) through the cat's skeleton. Report distances
// from the ball center in logical screen points, before AppKit pixel rounding.
// The matrix covers 4 tap origins, 4 scales, 2 refresh rates and 7 body shapes.
// It does not model arbitrary flicks, dragged balls or multi-display edges.
import Foundation

@main private enum PawContact {
    static func contacts(hz: Double, scale: Double, start: CGPoint) -> [Double] {
        let bounds = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let visible = CGRect(x: 0, y: 111, width: 1512, height: 838)
        let motion = Motion()
        var ball = YarnPhysics()
        motion.reset(at: start, time: 100)
        ball.place(start)
        ball.begin(start, time: 100)
        ball.release(time: 100, bounds: visible)
        var due = 0.0
        var key = ""
        var errors = [Double]()
        for i in 1...Int(hz * 2.5) {
            let time = 100 + Double(i) / hz
            let impact = ball.tick(1 / hz, time: time, bounds: visible, pet: motion.anchor, scale: scale)
            if impact != .none {
                key = impact == .kick ? "left" : "both"
                motion.trigger(key, at: time)
                due = time + 0.33 * Rig.duration[key]!
            }
            let f = motion.frame(
                time: time, target: ball.position, region: bounds, scale: scale, pressed: false, toy: true)
            if due > 0 && time >= due {
                let a = Rig.solve(f.pose, yaw: f.yaw)
                let paw = key == "both" ? (a.limbs[0][3] + a.limbs[1][3]) / 2 : a.limbs[0][3]
                let error = hypot(
                    ball.position.x - f.origin.x - paw.x * scale, ball.position.y - f.origin.y + paw.y * scale
                )
                errors.append(error)
                due = 0
            }
        }
        precondition(errors.count == 2, "Expected both a kick and a catch")
        return errors
    }
    static func main() {
        var errors = [Double]()
        for hz in [60.0, 120.0] {
            for scale in [0.58, 0.82, 1.04, 1.28] {
                for start in [
                    CGPoint(x: 220, y: 245), CGPoint(x: 1400, y: 850), CGPoint(x: 713, y: 445),
                    CGPoint(x: 1410, y: 150),
                ] {
                    errors += contacts(hz: hz, scale: scale, start: start)
                }
            }
        }
        errors.sort()
        precondition(errors.last! < 3, "Missed the center of the rolling ball")
        print(
            "PASS", errors.count, "rolling-ball contacts in points, median", errors[errors.count / 2], "p95",
            errors[errors.count * 95 / 100], "max", errors.last!)
    }
}
