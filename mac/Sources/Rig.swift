// InkyPaw — the same continuous joint channels as the Canvas version.
// Local X goes across the shoulders, Y points up, Z points toward the nose.
import Foundation

struct Pose {
    var hip = SIMD3<Double>(0, 25, -15)
    var shoulder = SIMD3<Double>(0, 27, 14)
    var skull = SIMD3<Double>(0, 50, 22)
    var feet: [SIMD3<Double>] = [[10, 5, 19], [-10, 5, 19], [10, 5, -14], [-10, 5, -14]]
    var turn = 0.0, lean = 0.0, bank = 0.0, bounce = 0.0
    var tilt = 0.0, nod = 0.0, look = 0.0, gaze = 0.0
    var tail = 0.88, bend = 1.05, sweep = 0.0, wave = 0.2, tip = 0.0, ear = 0.0
    var blink = 0.0, happy = 0.0, `open` = 0.0, spin = 0.0
    var stars = 0.0, z = 0.0, love = 0.0, swat = 0.0
    var message = 0.0, clock = 0.0, sit = 0.0, fold = 0.0, impact = 0.0
}

private struct Projection {
    let cs, sn, bc, bs, lc, ls, pivot, bounce: Double
    static let ce = cos(0.38), se = sin(0.38)

    init(_ p: Pose, _ yaw: Double) {
        cs = cos(yaw)
        sn = sin(yaw)
        bc = cos(p.bank)
        bs = sin(p.bank)
        lc = cos(p.lean)
        ls = sin(p.lean)
        pivot = 24 - 4 * p.fold
        // Raise the pivot through a fall so the head clears the ground.
        if abs(p.bank) > 0.2 || abs(p.lean) > 0.2 {
            let h = p.skull
            let crown = (h.y - pivot) * lc * bc - h.z * ls * bc + h.x * bs + pivot
            bounce = p.bounce + max(0, 19 - crown)
        } else {
            bounce = p.bounce
        }
    }

    func apply(_ v: SIMD3<Double>) -> SIMD3<Double> {
        let vertical = (v.y - pivot) * lc - v.z * ls
        let along = v.z * lc + (v.y - pivot) * ls
        let side = v.x * bc - vertical * bs
        let up = v.x * bs + vertical * bc + pivot + bounce
        let depth = along * cs - side * sn
        return [
            side * cs + along * sn, depth * Self.se - up * Self.ce,
            depth * Self.ce + up * Self.se,
        ]
    }
}

// The first two coordinates are in view points, with positive Y down.
// The third coordinate allows the painter to resolve depth and ground shadows.
struct Skeleton {
    let limbs: [[SIMD3<Double>]]
    var ears: [[SIMD3<Double>]]
    var tail: [SIMD3<Double>]
    let head, hip, chest: SIMD3<Double>
    let theta, faceYaw, reach, profile: Double
    var width: Double
    let yaw: Double
    fileprivate let projection: Projection

    func project(_ v: SIMD3<Double>) -> SIMD3<Double> { projection.apply(v) }
}

enum Rig {
    static let duration: [String: Double] = [
        "idle": 4, "walk": 0.72, "run": 0.44, "sit": 4,
        "loading": 3.2, "lie": 2.1, "sleep": 3.6, "wake": 2.8,
        "left": 0.42, "right": 0.42, "both": 0.52, "fall": 3.6,
        "purr": 2.6, "stretch": 2.8, "meow": 1.1, "roll": 0.64,
    ]

    private static func ramp(_ x: Double, _ a: Double, _ b: Double) -> Double {
        let u = min(1, max(0, (x - a) / (b - a)))
        return u * u * (3 - 2 * u)
    }

    private static func pulse(_ x: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
        ramp(x, a, b) * ramp(x, d, c)
    }

    static func blend(_ a: Pose, _ b: Pose, _ f: Double) -> Pose {
        if f <= 0 { return a }
        if f >= 1 { return b }
        func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * f }
        func arc(_ x: Double, _ y: Double) -> Double { x + atan2(sin(y - x), cos(y - x)) * f }
        func point(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { x + (y - x) * f }
        var p = a
        p.hip = point(a.hip, b.hip)
        p.shoulder = point(a.shoulder, b.shoulder)
        p.skull = point(a.skull, b.skull)
        for i in p.feet.indices { p.feet[i] = point(a.feet[i], b.feet[i]) }
        p.turn = arc(a.turn, b.turn)
        p.bank = arc(a.bank, b.bank)
        p.lean = arc(a.lean, b.lean)
        p.tip = arc(a.tip, b.tip)
        p.clock = arc(a.clock, b.clock)
        p.bounce = mix(a.bounce, b.bounce)
        p.tilt = mix(a.tilt, b.tilt)
        p.nod = mix(a.nod, b.nod)
        p.look = mix(a.look, b.look)
        p.gaze = mix(a.gaze, b.gaze)
        p.tail = mix(a.tail, b.tail)
        p.bend = mix(a.bend, b.bend)
        p.sweep = mix(a.sweep, b.sweep)
        p.wave = mix(a.wave, b.wave)
        p.ear = mix(a.ear, b.ear)
        p.blink = mix(a.blink, b.blink)
        p.happy = mix(a.happy, b.happy)
        p.open = mix(a.open, b.open)
        p.spin = mix(a.spin, b.spin)
        p.stars = mix(a.stars, b.stars)
        p.z = mix(a.z, b.z)
        p.love = mix(a.love, b.love)
        p.swat = mix(a.swat, b.swat)
        p.message = mix(a.message, b.message)
        p.sit = mix(a.sit, b.sit)
        p.fold = mix(a.fold, b.fold)
        p.impact = mix(a.impact, b.impact)
        return p
    }

    private static func elbow(_ a: SIMD3<Double>, _ b: SIMD3<Double>, front: Bool) -> SIMD3<Double> {
        let delta = b - a
        let length = hypot(delta.y, delta.z)
        let d = length == 0 ? 1 : length
        let segment = front ? 11.3 : 11.7
        let offset = sqrt(max(0.2, segment * segment - (d * d + delta.x * delta.x) * 0.25))
        let bend = (front ? 1.0 : -1.0) * min(segment * 0.82, offset)
        var m = a + delta * 0.5
        m.y -= delta.z * bend / d
        m.z += delta.y * bend / d
        return m
    }

    static func solve(_ p: Pose, yaw: Double, tailLag: Double = 0, headTurn: Double = 0) -> Skeleton {
        let yaw = yaw + p.turn
        let camera = Projection(p, yaw)
        let limbs = p.feet.enumerated().map { i, end -> [SIMD3<Double>] in
            let front = i < 2
            var joint = front ? p.shoulder : p.hip
            joint.x += i % 2 == 0 ? 9 : -9
            joint.y -= front ? 1 : 0
            let ankle = end + SIMD3<Double>(0, 1.3, -3.5)
            let knee = elbow(joint, ankle, front: front)
            return [camera.apply(joint), camera.apply(knee), camera.apply(ankle), camera.apply(end)]
        }

        // Build a continuous 16-segment tail, with inertia increasing towards the tip.
        var current = p.hip + SIMD3<Double>(0, 3 - p.sit * 6, -9)
        var tail = [SIMD3<Double>]()
        tail.reserveCapacity(17)
        tail.append(camera.apply(current))
        for i in 0..<16 {
            let u = Double(i) / 16
            let wave = sin(p.tip + u * 4)
            let a = p.tail + p.bend * u + p.wave * wave * u + 0.11 * sin(.pi * u)
            let side = p.sweep * (1 + u) + tailLag * u + 0.14 * wave
            current.x += 3.15 * cos(a) * sin(side)
            current.y = max(3, current.y + 3.15 * sin(a))
            current.z -= 3.15 * cos(a) * cos(side)
            tail.append(camera.apply(current))
        }
        let head = camera.apply(p.skull)
        let axis = camera.apply(p.skull + SIMD3<Double>(0, 10, 0))
        let theta = atan2(axis.x - head.x, head.y - axis.y) + p.tilt
        let faceYaw = yaw + p.look - 0.24 * sin(yaw * 2) * p.sit + headTurn
        let reach = cos(faceYaw)
        let profile = sin(faceYaw)
        let width = sqrt(576 * reach * reach + 306.25 * profile * profile)
        let ct = cos(theta)
        let st = sin(theta)
        func local(_ x: Double, _ y: Double) -> SIMD3<Double> {
            [head.x + x * ct - y * st, head.y + x * st + y * ct, head.z]
        }
        let ears = [-1.0, 1.0].map { s -> [SIMD3<Double>] in
            let xf = reach * s * 14 - profile * 2
            let rise = 32.5 + (s == 1 ? 1.4 : 0) - s * profile * 4 - 4 * p.ear
            let top = reach * s * (15 + 5 * p.ear) - profile * (4 + p.ear * 6)
            return [local(xf, -8), local(xf + (top - xf) * 0.47, -rise * 0.66), local(top, -rise)]
        }
        return Skeleton(
            limbs: limbs, ears: ears, tail: tail,
            head: head, hip: camera.apply(p.hip), chest: camera.apply(p.shoulder),
            theta: theta, faceYaw: faceYaw, reach: reach, profile: profile, width: width,
            yaw: yaw, projection: camera)
    }

    static func sample(_ clip: String, _ t: Double, dragging: Bool = false, seated: Bool = false) -> Pose {
        var p = Pose()
        let v = t * Double.pi * 2
        p.tip = v
        p.clock = v
        p.blink = pulse(t, 0.34, 0.364, 0.37, 0.4)
        p.ear = pulse(t, 0.7, 0.74, 0.75, 0.79) * 0.59
        p.skull.y += sin(v) * 1.12
        p.shoulder.y += 0.75 * sin(v)
        p.tilt = 0.028 * sin(v * 2)
        p.look = 0.08 * sin(v)
        p.sweep = 0.06 * cos(v)
        switch clip {
        case "walk", "run":
            locomotion(&p, v, fast: clip == "run")
        case "sit":
            upright(&p, v)
        case "loading":
            upright(&p, v)
            p.spin = 1
            p.clock = v * 4
            p.nod = 0.12 * sin(2 * v)
            p.tilt = 0.15 * sin(2 * v)
            p.gaze = 0.45
        case "lie":
            upright(&p, v)
            var bed = Pose()
            asleep(&bed, v)
            p = blend(p, bed, ramp(t, 0.08, 0.78))
            p.z *= ramp(t, 0.81, 1)
            p.blink = pulse(t, 0.1, 0.25, 0.36, 0.44) + ramp(t, 0.65, 0.93)
        case "sleep":
            asleep(&p, v)
        case "wake":
            asleep(&p, 0)
            p = blend(p, Pose(), ramp(t, 0.04, 0.4))
            p.z = 1 - ramp(t, 0, 0.14)
            p.blink = 1 - ramp(t, 0.035, 0.13)
            p.skull.y += pulse(t, 0.1, 0.25, 0.32, 0.5) * 9
            stretch(&p, min(1, max(0, (t - 0.34) / 0.66)))
            p.ear += pulse(t, 0.14, 0.23, 0.24, 0.3) * 0.8
        case "left", "right", "both":
            swat(&p, t, side: clip == "both" ? 0 : (clip == "left" ? 1 : -1))
        case "fall":
            let flat = ramp(t, 0.22, 0.35) - ramp(t, 0.72, 0.97)
            p.turn = Double.pi * 4 * ramp(t, 0, 0.35)
            p.bank = 1.74 * flat + 0.13 * flat * sin(v * 5)
            p.bounce = 15 * pulse(t, 0.17, 0.27, 0.27, 0.35) + 4 * pulse(t, 0.35, 0.39, 0.39, 0.45)
            p.stars = pulse(t, 0.21, 0.34, 0.77, 0.94)
            p.skull.y += 5 * sin(v * 5) * flat
            p.feet[0].x += 16 * flat
            p.feet[2].x += 16 * flat
            p.feet[1].y += 15 * flat
            p.feet[3].y += 11 * flat
            p.nod = 0.25 * flat
            p.ear = 0.7 * flat
            p.clock = v * 3
            p.tail -= 1.29 * flat
            p.bend -= flat * 0.6
            p.sweep = -0.08 * flat
            for i in 0..<4 {
                p.feet[i].z += flat * (i < 2 ? 7 : -6)
                p.feet[i].y += flat * 4 * (1 + sin(6 * v + Double(i)))
            }
        case "purr":
            p.turn = Double.pi * 2 * ramp(t, 0.2, 0.8)
            p.love = pulse(t, 0, 0.1, 0.83, 1)
            p.happy = p.love
            p.bounce = 2 * abs(sin(v * 3))
            p.tilt = 0.115 * sin(v * 3)
            p.ear = 0.32
            p.wave = 0.42
            p.skull.x = 1.2 * sin(16 * v)
            p.tail = 1.17
            p.clock = v * 2
            for i in 0..<4 {
                p.feet[i].y += max(0, sin(4 * v + .pi * Double(i % 2))) * 6
            }
        case "stretch":
            stretch(&p, t)
        case "meow":
            if seated { upright(&p, v) }
            let a = pulse(t, 0, 0.18, 0.55, 0.95)
            p.happy = a
            p.nod = -0.3 * a
            p.skull.y += 4 * a
            p.ear = 0.22 * a
            p.open = a * (0.85 + 0.15 * sin(v * 2))
            p.message = a
            p.tilt = -0.095 * a
            p.wave = 0.27
        case "roll":
            asleep(&p, 0)
            p.skull = [0, 24, 12]
            p.turn = 0
            p.lean = v
            p.fold = 1
            p.z = 0
            p.hip = [0, 17, -8]
            p.shoulder = [0, 18, 7]
            p.bounce = 2 * sin(v) * sin(v)
            p.tail = -0.4
            p.sweep = 1
            p.bend = -0.45
            p.clock = v
            p.ear = 0.66
        default:
            break
        }
        if dragging {
            p.skull.y -= 14
            p.shoulder.y -= 11
            p.skull.z += 3
            p.feet[0] = [5, 6, 45]
            p.feet[1] = [-5, 6, 45]
            p.ear = 0.32
        }
        return p
    }

    private static func upright(_ p: inout Pose, _ v: Double) {
        p.sit = 1
        p.hip = [0, 14, -14]
        p.shoulder = [0, 36, 10]
        p.skull = [0, 64 + 1.4 * sin(v), 15]
        p.feet = [[9, 5, 17], [-9, 5, 17], [11, 5, -6], [-11, 5, -6]]
        p.tail = -0.68
        p.bend = 0.57 + 0.18 * sin(v)
        p.sweep = 0.75 + 0.4 * cos(v)
        p.wave = 0.16
        p.look = 0.035 * sin(v)
        p.nod = 0.05 * cos(v)
        p.tilt = 0.065 * sin(v * 2)
    }

    private static func asleep(_ p: inout Pose, _ v: Double) {
        p.fold = 1
        p.hip = [1, 13, -13]
        p.shoulder = [-1, 13, 10]
        p.skull = [-7, 18 + sin(v) * 0.75, 22]
        p.feet = [[9, 5, 19], [-9, 5, 22], [9, 5, -12], [-9, 5, -12]]
        p.bend = -1.2
        p.tail = -0.32
        p.wave = 0.05
        p.sweep = 0.9
        p.tilt = -0.17
        p.blink = 1
        p.look = 0.25
        p.nod = -0.1
        p.ear = 0.35
        p.z = 0.94
        p.tip = v
    }

    private static func stretch(_ p: inout Pose, _ t: Double) {
        let extensionPhase = pulse(t, 0, 0.33, 0.7, 1)
        let release = pulse(t, 0.61, 0.81, 0.87, 1)
        p.shoulder.y -= 16 * extensionPhase
        p.shoulder.z += 5 * extensionPhase
        p.hip.y += 6 * extensionPhase - 8 * release
        p.skull = [0, 50 - 29 * extensionPhase + 7 * release, 22 + 7 * extensionPhase - 6 * release]
        p.nod = 0.15 * extensionPhase - 0.25 * release
        p.blink = extensionPhase
        p.wave += 0.2 * extensionPhase
        p.ear = 0.4 * extensionPhase
        p.tail += 0.16 * extensionPhase
        p.bend -= 0.8 * extensionPhase
        for i in 0..<4 {
            p.feet[i].z += i < 2 ? extensionPhase * 23 : -6 * extensionPhase - 7 * release
        }
    }

    private static func locomotion(_ p: inout Pose, _ v: Double, fast: Bool) {
        let stride = fast ? 16.3 : 10
        let beat = fast ? sin(v) : sin(2 * v)
        let sway = sin(v - 0.7)
        p.blink = 0
        p.ear = 0.15 + 0.09 * beat
        p.hip.x = 1.55 * sway
        p.shoulder.x = -1.2 * sway
        p.bounce = fast ? max(0, sin(v + 0.4)) * 5 : 0
        p.hip.y += fast ? 4 * sin(v + 0.45) : beat * 1.4
        p.shoulder.y += fast ? 3.8 * sin(v - 0.8) : -beat * 1.15
        if fast {
            p.shoulder.z += 3.8 * cos(v)
            p.hip.z -= 3.7 * cos(v)
        }
        let headLift = (fast ? 3.0 : 1.3) * sin((fast ? v : v * 2) - 1.25)
        p.skull = [-0.8 * sway, (fast ? 43 : 49) + headLift, fast ? 30 + 2 * cos(v) : 24]
        p.tilt = 0.035 * sway
        p.look = 0.04 * sway
        p.nod = fast ? 0.05 : 0.01
        p.tail = (fast ? 0.46 : 0.82) + 0.11 * cos(v)
        p.tip = -v
        p.wave = 0.22
        p.sweep = 0.15 * sway

        // Advance each contact point on the ground and lift on the return arc.
        let offsets: SIMD4<Double> = fast ? [0, 0.73, .pi + 0.24, .pi + 0.97] : [0, .pi, .pi + 0.62, 0.62]
        for i in 0..<4 {
            let a = v + offsets[i]
            let lift = max(0, sin(a))
            p.feet[i].y += lift * sqrt(lift) * (fast ? 11 : 7.7)
            p.feet[i].z += -cos(a) * stride + (fast ? (i < 2 ? 4 : -3) : 0)
        }
    }

    private static func swat(_ p: inout Pose, _ t: Double, side: Double) {
        let strike = pulse(t, 0.16, 0.33, 0.46, 0.92)
        let prep = pulse(t, 0, 0.16, 0.18, 0.34)
        p.swat = strike
        p.impact = pulse(t, 0.28, 0.36, 0.43, 0.93)
        p.bounce = prep * 2
        p.skull = [-side * 3 * strike, 50 + 6 * prep - 13 * strike, 22 + 6 * strike]
        p.tilt = -0.11 * side * strike
        p.shoulder.y += 4 * prep - 9 * strike
        p.wave = 0.35
        p.nod = 0.2 * strike
        p.blink = 0.12 * strike
        let reach = 10 + 29 * prep + (side != 0 ? -9 : 1) * strike
        let lift = 8 * max(0, sin((t - 0.08) * .pi * 4)) * pulse(t, 0, 0.13, 0.21, 0.32)
        for i in 0..<2 where side == 0 || (i == 0) == (side == 1) {
            p.feet[i] = [i == 0 ? reach : -reach, 5 + 45 * prep + lift, 19 + 5 * prep + 32 * strike]
        }
    }
}
