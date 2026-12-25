import CoreGraphics
import Foundation

@inline(__always) func limit(_ x: Double, _ lo: Double = 0, _ hi: Double = 1) -> Double { min(hi, max(lo, x)) }
@inline(__always) func nearest(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
@inline(__always) func smooth(_ x: Double) -> Double {
    let a = limit(x)
    return a * a * (3 - 2 * a)
}
@inline(__always) func blendRate(_ seconds: Double, _ rate: Double) -> Double { 1 - exp(-seconds * rate) }

struct PetFrame {
    var origin: CGPoint
    var pose: Pose
    var yaw: Double
    var lag: Double
    var gaze: Double
    var clip: String
}

// All positions are in the macOS screen coordinate system (up is positive).
// Heading zero looks toward the viewer. Motion is integrated in real time.
final class Motion {
    private let home = -0.565
    private var position = CGPoint.zero, previous = CGPoint.zero
    private var yaw = -0.565, heading = -0.565, angular = 0.0, lag = 0.0, speed = 0.0
    private var lastTime = 0.0, lastMotion = 0.0, activeTime = 0.0, wakeTime = -100.0
    private var clipBegan = 0.0, transition = 0.18, before: Pose?, current = Pose()
    private(set) var clip = "idle"
    private var action = "", start = 0.0, until = 0.0, scrollSign = 1.0
    private var lastShake = -100.0
    private var path = [(Double, CGPoint)]()
    private var dragging = false
    private var stride = Stride()
    private var attention = Attention()
    private var flight: Pounce?
    private var pounceAfter = -100.0
    private var approach: Double?
    private var cuePounce = false
    private var strikeYaw: Double?
    var loading = false
    var onAction: ((String) -> Void)?
    var onClip: ((String, String) -> Void)?
    var quiet: Bool { clip == "sleep" && action.isEmpty }
    var idle: Bool { (clip == "sleep" || clip == "sit") && action.isEmpty && !dragging }
    var anchor: CGPoint { position }

    func reset(at point: CGPoint, time: Double) {
        if clip == "pet" { onClip?(clip, "idle") }
        attention = Attention()
        stride = Stride()
        flight = nil
        approach = nil
        cuePounce = false
        strikeYaw = nil
        pounceAfter = time
        start = time - 1
        position = point
        previous = point
        lastTime = time
        activeTime = time
        lastMotion = time - 1
        heading = home
        yaw = home
        speed = 0
        lag = 0
        angular = 0
        lastShake = time - 1
        path.removeAll()
        dragging = false
        wakeTime = -100
        clipBegan = time
        before = nil
        current = Pose()
        action = ""
        clip = "idle"
        loading = false
    }
    func trigger(_ name: String, at now: Double, sign: Double = 1) {
        let manual = name == "pounce" || name == "pet"
        guard manual || Rig.duration[name] != nil else { return }
        let length = Rig.duration[name] ?? 2.15
        approach = nil
        flight = nil
        attention = Attention()
        strikeYaw = nil
        cuePounce = name == "pounce"
        if cuePounce {
            loading = false
            wakeTime = -100
            action = ""
            return
        }
        // While the volume slider moves, extend the call without rewinding its mouth every tick.
        if name == "meow" && action == "meow" && now - start < 0.62 {
            until = now + length
            start = max(start, now - 0.29)
            return
        }
        if name == "roll", action == "roll", now < until {
            until = now + length
            return
        }
        if name == "roll" { scrollSign = sign < 0 ? -1 : 1 }
        wakeTime = -100
        start = now
        until = now + length
        action = name
        activeTime = now
        loading = false
        onAction?(name)
    }
    private func shake(_ point: CGPoint, _ now: Double) {
        if now - lastShake < 1.6 || !action.isEmpty || loading { return }
        path.removeAll { now - $0.0 > 0.61 }
        if let a = path.last?.1, hypot(point.x - a.x, point.y - a.y) < 7 { return }
        path.append((now, point))
        guard path.count >= 5 else { return }
        for axis in [\CGPoint.x, \CGPoint.y] {
            var peak = path[0].1[keyPath: axis]
            var base = peak
            var dir = 0.0
            var light = 0
            var hard = 0
            for (_, p) in path {
                let value = p[keyPath: axis]
                let d = value - peak
                if dir == 0 || dir * d > 0 {
                    if dir == 0 && abs(d) < 7 { continue }
                    dir = d > 0 ? 1 : -1
                    peak = value
                } else if abs(d) > 13 {
                    if abs(base - peak) > 19 { light += 1 }
                    if abs(base - peak) > 106 { hard += 1 }
                    base = peak
                    peak = value
                    dir = -dir
                }
            }
            if hard >= 3 || light >= 5 {
                lastShake = now
                path.removeAll()
                trigger(hard >= 3 ? "fall" : "purr", at: now)
                break
            }
        }
    }
    func frame(
        time now: Double, target: CGPoint, region: CGRect, scale: Double,
        pressed: Bool, toy: Bool, shakeEnabled: Bool = true
    ) -> PetFrame {
        if lastTime == 0 || now - lastTime > 1 { reset(at: target, time: now) }
        let dt = limit(now - lastTime, 0.001, 0.055)
        lastTime = now
        if !action.isEmpty && now >= until {
            action = ""
            activeTime = now
        }
        let dx = target.x - previous.x
        let dy = target.y - previous.y
        let distance = hypot(dx, dy)
        if toy || pressed { pounceAfter = max(pounceAfter, now + 0.42) }
        let free = !pressed && !toy && !loading && action.isEmpty
        let gap = hypot(position.x - target.x, position.y - target.y)
        if action == "pet" && (pressed || toy || (now - start > 0.32 && gap > 145 * scale)) { action = "" }

        // A seated pet holds the same footprint while watching small nearby
        // movements. Measure strokes around the projected head of the cat.
        let seated = (clip == "sit" || clip == "pet") && current.sit > 0.7
        let watching = seated && free && !cuePounce && gap < 114 * scale
        if watching {
            let head = current.skull
            let x = head.x * cos(yaw) + head.z * sin(yaw)
            let y = cos(0.38) * head.y - sin(0.38) * (head.z * cos(yaw) - head.x * sin(yaw))
            attention.update(
                at: now, dt: dt, dx: (target.x - position.x) / scale - x,
                dy: (target.y - position.y) / scale - y, travel: distance > 0.32 ? distance / scale : 0)
            if distance > 0.32 || attention.petting { activeTime = now - 1.45 }
        } else {
            attention = Attention()
        }
        if distance > 0.32 {
            let raw = atan2(dx, -dy)
            if !watching {
                heading =
                    now - lastMotion > 0.115 ? raw : nearest(heading + nearest(raw - heading) * blendRate(dt, 41))
                lastMotion = now
                activeTime = now
            }
            previous = target
            if attention.nearHead || attention.petting || flight != nil {
                path.removeAll()
            } else if !toy && !pressed && shakeEnabled {
                shake(target, now)
            }
        }

        // Long pointer movements get a brief run-up. Launch only after closing
        // some distance and when the cursor has slowed, never during a drag.
        if let jump = flight {
            let drift = hypot(target.x - jump.cursor.x, target.y - jump.cursor.y)
            if !free || now - jump.begin >= jump.duration || drift > 132 * scale {
                flight = nil
                speed = 0
            }
        }
        let eligible = free && action.isEmpty && region.contains(position) && !watching
        if eligible && flight == nil && now > pounceAfter && gap > max(346, 370 * scale) && approach == nil {
            approach = now
        }
        if !eligible || gap < 145 * scale || now - (approach ?? now) > 0.44 {
            approach = nil
        }
        let launch = approach.map { now - $0 >= 0.063 && gap < 375 * scale && distance / dt < 590 } ?? false
        if (cuePounce && !pressed && !toy) || launch {
            flight = Pounce(
                time: now, origin: position, target: target, bounds: region,
                scale: scale, preview: cuePounce)
            pounceAfter = now + 3.4
            approach = nil
            wakeTime = -100
            path.removeAll()
        }
        cuePounce = false
        if flight != nil { activeTime = now }
        let since = now - lastMotion
        let wasDragging = dragging
        dragging = toy || (pressed && (dragging || distance > 1.8) && now - start > 0.12)
        if dragging {
            activeTime = now
            if !toy && ["left", "both"].contains(action) { action = "" }
        }
        if wasDragging != dragging { path.removeAll() }
        let tapping = ["left", "right", "both"].contains(action)
        let resting = loading || !action.isEmpty || watching || (since > 0.72 && !dragging)
        var desired = flight?.yaw ?? (resting ? home : heading)
        if toy && (tapping || action.isEmpty) {
            if tapping && strikeYaw == nil {
                let pointing = atan2(target.x - position.x, (position.y - target.y + 4.64 * scale) / sin(0.38))
                strikeYaw = gap > 12 * scale ? pointing : yaw
            }
            // Do not swivel toward the neutral pose while either paw is in the air.
            desired = strikeYaw ?? (since > 0.08 ? yaw : heading)
            if !wasDragging && !tapping {
                desired = atan2(target.x - position.x, (position.y - target.y + 4.64 * scale) / sin(0.38))
                heading = desired
            }
        }
        if !tapping || !toy { strikeYaw = nil }
        let diff = nearest(desired - yaw)
        let freq = tapping ? 28.0 : flight != nil ? 23 : resting ? 8.4 : 18.5
        let turn = diff * blendRate(dt, freq)
        angular += (limit(turn / dt, -12, 12) - angular) * blendRate(dt, 16)
        yaw = nearest(yaw + turn)
        lag += (limit(angular * 0.092, -1.15, 1.15) - lag) * blendRate(dt, 6.7)

        let lead = tapping ? 50.0 : dragging ? 49.0 : resting ? 82.0 : 43.0
        var tx = target.x - sin(yaw) * lead * scale
        var ty = target.y + (resting && !tapping ? 8 : cos(yaw) * lead * 0.37) * scale
        if toy {
            // The extended paws reach the ball at the bottom of the stroke.
            let reach = tapping ? 51.0 : 45.0
            tx = target.x - sin(yaw) * reach * scale
            ty = target.y + (cos(yaw) * reach * sin(0.38) - 5 * cos(0.38)) * scale
        }
        if toy && tapping && distance > 0.32 {
            // Cancel the exponential follower’s small tracking lag for a rolling ball.
            let compensation = min(9 / distance, 1 / expm1(44 * dt))
            tx += dx * compensation
            ty += dy * compensation
        }
        let extra = ["meow", "purr", "pet"].contains(action) || attention.petting ? 158.0 : 114.0
        let margin = (toy ? 42 : action == "fall" ? 85.0 : 74.0) * scale
        if resting && !toy && !tapping && tx > region.maxX - margin - 20 { tx = target.x - 55 * scale }
        if watching && action.isEmpty {
            tx = position.x
            ty = position.y
        }
        tx = limit(tx, region.minX + margin, region.maxX - margin)
        ty = limit(ty, region.minY + 37 * scale, region.maxY - extra * scale)
        let rx = tx - position.x
        let ry = ty - position.y
        let d = hypot(rx, ry)
        let follow = min(blendRate(dt, tapping ? 44 : 21), max(tapping ? 2550 : 1580, d * 7) * dt / max(0.001, d))
        if let jump = flight {
            position = jump.point(now)
            speed = 0
        } else {
            position.x += rx * follow
            position.y += ry * follow
            speed += (d * follow / dt - speed) * blendRate(dt, 15.5)
        }
        let idleTime = now - activeTime
        let moving = (speed > 27 && since < 0.82) || since < 0.115
        var next = "idle"
        if !action.isEmpty {
            next = action
        } else if flight != nil {
            next = "pounce"
        } else if attention.petting {
            next = "pet"
        } else if loading {
            next = "loading"
        } else if dragging {
            next = moving ? "walk" : "idle"
        } else if moving && !watching {
            next = speed > (clip == "run" ? 355 : 480) ? "run" : "walk"
        } else if idleTime > 8.2 {
            next = "sleep"
        } else if idleTime > 6.1 {
            next = "lie"
        } else if idleTime > 1.38 {
            next = "sit"
        }

        func movingClip(_ name: String) -> Bool { name == "walk" || name == "run" }
        if next != clip || (wasDragging != dragging) {
            if clip == "sleep" && action.isEmpty && !dragging && flight == nil { wakeTime = now }
            if !movingClip(next) || !movingClip(clip) || dragging != wasDragging {
                before = current
                transition =
                    tapping
                    ? 0.052 : next == "pounce" ? 0.083 : next == "sit" ? 0.34 : next == "sleep" ? 0.21 : 0.14
                clipBegan = now
            }
            if clip != next { onClip?(clip, next) }
            clip = next
        }
        let duration = Rig.duration[clip] ?? 1
        var t = ((now - clipBegan) / duration).truncatingRemainder(dividingBy: 1)
        var goal: Pose
        if movingClip(clip) {
            goal = stride.advance(dt: dt, speed: speed / scale, dragging: dragging)
        } else if let flight {
            goal = flight.pose(now)
        } else if clip == "sit" || clip == "pet" {
            let age = now - clipBegan
            goal = attention.seated(
                Rig.sample("sit", (age / 4).truncatingRemainder(dividingBy: 1)), pet: clip == "pet", age: age)
        } else {
            if !action.isEmpty {
                t = limit((now - start) / duration)
                if clip == "roll" {
                    t = ((now - start) / duration).truncatingRemainder(dividingBy: 1)
                    if scrollSign < 0 { t = 1 - t }
                }
            } else if clip == "lie" {
                t = limit((idleTime - 6.1) / duration)
            }
            goal = Rig.sample(clip, t, dragging: dragging && action.isEmpty, seated: clip == "meow")
        }
        if now - wakeTime < 1.35 && action.isEmpty && !dragging {
            let age = now - wakeTime
            let wake = Rig.sample("wake", limit(age / 1.35))
            goal = Rig.blend(
                wake, goal, max(smooth((age - 1.01) / 0.34), smooth((age - 0.11) / 0.38) * limit(speed / 120)))
            if age > 0.5 && speed > 150 { wakeTime = -100 }
        }
        if let old = before {
            current = Rig.blend(old, goal, smooth((now - clipBegan) / transition))
            if now - clipBegan >= transition { before = nil }
        } else {
            current = goal
        }
        return PetFrame(
            origin: position, pose: current, yaw: yaw, lag: lag, gaze: limit(diff * 0.3, -0.36, 0.36), clip: clip)
    }
}
