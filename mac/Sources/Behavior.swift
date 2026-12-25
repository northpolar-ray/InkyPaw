import CoreGraphics
import Foundation

// A single phase is shared by all four paws. Interpolate contact timing, not
// finished foot positions: averaging two opposed legs would cancel the stride.
struct Stride {
    private var phase = 0.0
    private var gallop = 0.0

    mutating func advance(dt: Double, speed: Double, dragging: Bool) -> Pose {
        let desired = dragging ? 0 : smooth((speed - 208) / 430)
        let frequency = limit(0.61 + 3.45 * speed / (speed + 410), 0.61, 3.95)
        let step = frequency * dt
        // Keep every leg moving forwards in its cycle even on sudden reversals.
        gallop += limit((desired - gallop) * blendRate(dt, 12), -1.6 * step, 1.6 * step)
        phase = (phase + step).truncatingRemainder(dividingBy: 1)
        let walk = Rig.sample("walk", phase, dragging: dragging)
        let run = Rig.sample("run", phase, dragging: dragging)
        var pose = Rig.blend(walk, run, gallop)
        let walking = SIMD4<Double>(0, 0.50, 0.60, 0.10)
        let running = SIMD4<Double>(0, 0.12, 0.55, -0.34)
        let offsets = walking + (running - walking) * gallop
        let air = 0.40 + 0.23 * gallop
        let stride = (6.5 + 4.4 * smooth(speed / 175) + 6.7 * gallop)
        var grounded = false
        for i in 0..<4 where !(dragging && i < 2) {
            let t = phase + offsets[i] - floor(phase + offsets[i])
            let swing = limit(t / air)
            let rise = max(0, sin(.pi * swing))
            let down = limit((t - air) / (1 - air))
            let footTravel = smooth(swing) - 0.75 * down - 0.25 * smooth(down)
            let fore = i < 2
            pose.feet[i].z = (fore ? 19 + 4 * gallop : -14 - 3 * gallop) + stride * (2 * footTravel - 1)
            pose.feet[i].y = 5 + rise * sqrt(rise) * (7.5 + 4 * gallop) * (1.12 - 0.24 * swing)
            pose.feet[i].x *= 1 - 0.13 * rise
            if t >= air { grounded = true }
        }
        // Let the spine bob independently; only lift the body when all paws are airborne.
        let impulse = max(0, pose.feet.reduce(Double.infinity) { min($0, $1.y) } - 5)
        pose.bounce = grounded ? 0 : impulse * 0.52
        return pose
    }
}

struct Attention {
    private var charge = 0.0
    private var focusX = 0.0
    private var focusY = 0.0
    private var lastTouch = -100.0
    private(set) var petting = false
    private(set) var nearHead = false
    mutating func update(at now: Double, dt: Double, dx: Double, dy: Double, travel: Double) {
        focusX += (limit(dx / 56, -1, 1) - focusX) * blendRate(dt, 13)
        focusY += (limit(dy / 55, -1, 1) - focusY) * blendRate(dt, 10)
        let radius = hypot(dx / 31, dy / 32)
        nearHead = radius < (petting ? 1.40 : 1)
        if nearHead && travel > 0.10 && travel / dt < 560 {
            lastTouch = now
            charge += min(dt, travel / 88)
        } else if now - lastTouch > 0.085 {
            charge = max(0, charge - dt * 1.4)
        }
        if petting {
            if !nearHead || now - lastTouch > 0.86 {
                self = Attention()
            }
        } else if charge >= 0.115 {
            petting = true
        }
    }

    func seated(_ pose: Pose, pet: Bool, age: Double) -> Pose {
        var p = pose
        p.look += 0.67 * focusX + 0.31
        p.nod -= 0.20 * focusY
        p.tilt += 0.085 * focusX
        p.skull.x += 2.2 * focusX
        p.skull.y += 1.8 * focusY
        if pet {
            let wave = 2 * Double.pi * age
            let rub = sin(wave)
            p.love = 1
            p.happy = 1
            p.look *= 0.60
            p.tilt += 0.21 * rub
            p.skull.x += 3.7 * rub
            p.skull.y += 2.4 - 1.8 * cos(wave * 2)
            p.shoulder.x += 1.8 * rub
            p.nod -= 0.12
            p.sweep += 0.10 * sin(wave - 0.38)
            p.ear = 0.23 + 0.18 * sin(2 * wave)
            p.clock = wave * 0.76
        }
        return p
    }
}

struct Pounce {
    let begin: Double
    let from: CGPoint
    let to: CGPoint
    let cursor: CGPoint
    let yaw: Double
    let lift: Double
    let flight: Double
    var duration: Double { 0.29 + flight }

    init(
        time: Double, origin: CGPoint, target: CGPoint, bounds: CGRect, scale: Double, preview: Bool
    ) {
        begin = time
        cursor = target
        from = origin
        var destination = target
        if preview {
            destination.x = origin.x + (origin.x < bounds.midX ? 130 : -130) * scale
            destination.y = origin.y - 16 * scale
        }
        let angle = atan2(destination.x - from.x, from.y - destination.y)
        let end = CGPoint(
            x: limit(destination.x - 39 * scale * sin(angle), bounds.minX + 77 * scale, bounds.maxX - 77 * scale),
            y: limit(destination.y + 14 * scale * cos(angle), bounds.minY + 39 * scale, bounds.maxY - 117 * scale)
        )
        to = end
        yaw = atan2(end.x - from.x, from.y - end.y)
        let range = hypot(end.x - from.x, end.y - from.y) / scale
        flight = limit(0.20 + range * 0.00036, 0.23, 0.35)
        let overhead = (bounds.maxY - max(from.y, to.y)) / scale - 102
        // Keep the ears below the top of the panel.
        lift = limit(min(overhead, 20 + range * 0.065), 5, 37)
    }

    private func progress(_ now: Double) -> Double { limit((now - begin - 0.115) / flight) }
    func point(_ now: Double) -> CGPoint {
        let u = progress(now)
        let t = 0.58 * u + 0.42 * smooth(u)
        return CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
    }

    func pose(_ now: Double) -> Pose {
        let age = now - begin
        let u = progress(now)
        let ground = age - 0.115 - flight
        let crouch = smooth(age / 0.092) * (1 - smooth(u / 0.23))
        let reach = smooth(u / 0.32) * (1 - smooth((u - 0.76) / 0.24))
        let land = smooth(ground / 0.055) * (1 - smooth((ground - 0.055) / 0.105))
        let low = crouch + 0.75 * land
        var p = Pose()
        p.hip.y -= 6.7 * low
        p.shoulder.y -= 10 * low
        p.skull.y -= 16 * low + reach * 5
        p.skull.z += low * 4 + reach * 8
        p.hip.z -= 4 * reach
        p.shoulder.z += 5.5 * reach
        p.bounce = 4 * lift * u * (1 - u)
        p.ear = 0.48 * reach + 0.26 * low
        p.tail += 0.31 * low - 0.66 * reach
        p.bend -= 0.72 * reach
        p.tip = -age * 8
        p.blink = 0.43 * land
        p.impact = 0.55 * land
        p.nod = 0.15 * low + 0.08 * reach
        for i in 0..<4 {
            let front = i < 2
            p.feet[i].z += (front ? 19 : -14) * reach + (front ? 4 : 2) * low
            p.feet[i].y += reach * (front ? 16 - 11 * u : 6 + 10 * u)
        }
        return p
    }
}
