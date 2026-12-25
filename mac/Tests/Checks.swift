import CoreGraphics
import Foundation

private struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

private func check(_ pass: Bool, _ why: @autoclosure () -> String) throws {
    if !pass { throw Failure(why()) }
}

private func canvas(_ width: Int, _ height: Int) throws -> CGContext {
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: flags)
    else { throw Failure("Could not create RGBA bitmap") }
    context.translateBy(x: 0, y: Double(height))
    context.scaleBy(x: 1, y: -1)
    return context
}

private let clips = [
    "idle", "walk", "run", "sit", "loading", "lie", "sleep", "wake",
    "left", "right", "both", "fall", "purr", "stretch", "meow", "roll",
]

private func drawChecks(_ renderer: CatRenderer, _ style: CatStyle) throws {
    print(style.title)
    try check(Set(Rig.duration.keys) == Set(clips), "Incomplete action list")
    // Draw past the panel edges so a cut-off bubble still gives its true bounds.
    let side = 512
    let panel = CGRect(x: -111.5, y: -170, width: 223, height: 223)
    var bounds = [String: CGRect]()
    let c = try canvas(side, side)
    let rgba = c.data!.assumingMemoryBound(to: UInt8.self)
    c.translateBy(x: 256, y: 384)
    c.scaleBy(x: 2, y: 2)
    var elapsed = [Double]()
    for clip in clips {
        var shapes = Set<Int>()
        for i in 0..<20 {
            let t = Double(i) / 20
            let yaw = 2 * Double.pi * t
            let p = Rig.sample(clip, t, seated: clip == "meow")
            let frame = PetFrame(
                origin: .zero, pose: p, yaw: yaw, lag: sin(yaw), gaze: 0.25 * cos(yaw), clip: clip)
            let s = Rig.solve(p, yaw: yaw, tailLag: frame.lag, headTurn: frame.gaze)
            let joints = s.limbs.flatMap { $0 } + s.ears.flatMap { $0 } + s.tail + [s.chest, s.hip, s.head]
            try check(
                joints.count == 42 && joints.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite },
                "Invalid skeleton for \(clip) frame \(i)")
            c.clear(CGRect(x: -128, y: -192, width: 256, height: 256))
            let begin = DispatchTime.now().uptimeNanoseconds
            renderer.render(
                c, frame: frame, style: style, bones: i == 19, loud: 1,
                focus: frame.focus(on: CGPoint(x: 42 * sin(yaw), y: -18), scale: 0.82))
            c.flush()
            elapsed.append(Double(DispatchTime.now().uptimeNanoseconds - begin) / 1_000_000)
            var area = 0
            var left = side
            var right = 0
            var top = side
            var bottom = 0
            for y in 0..<side {
                let row = rgba + (y * side * 4 + 3)
                for x in 0..<side {
                    let alpha = row[x * 4]
                    if alpha == 0 { continue }
                    left = min(left, x)
                    right = max(right, x + 1)
                    top = min(top, y)
                    bottom = max(bottom, y + 1)
                    if alpha > 127 { area += 1 }
                }
            }
            try check(
                (3200...80000).contains(area), "Empty or overfilled image for \(clip) frame \(i)")
            shapes.insert(area)
            let box = CGRect(
                x: Double(left - 256) / 2, y: Double(top - 384) / 2,
                width: Double(right - left) / 2, height: Double(bottom - top) / 2)
            bounds[clip] = (bounds[clip] ?? .null).union(box)
        }
        try check(shapes.count > 2, "No change in \(clip) silhouette")
    }
    let total = bounds.values.reduce(CGRect.null) { $0.union($1) }
    for (name, b) in clips.map({ ($0, bounds[$0]!) }) + [("all", total)] {
        print("  \(name)   x \(b.minX)…\(b.maxX)   y \(b.minY)…\(b.maxY)")
    }
    try check(panel.contains(total), "Pet touches outside the desktop panel")
    elapsed.sort()
    let mean = elapsed.reduce(0, +) / Double(elapsed.count)
    let p95 = elapsed[elapsed.count * 95 / 100]
    print(
        String(
            format: "PASS  16 actions × 20 frames = %d @2x, %.3f ms mean / %.3f ms p95 (offscreen)",
            elapsed.count, mean, p95))
}

private func styles(_ renderer: CatRenderer) throws {
    let suite = "InkyPaw.Tests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    try check(CatStyle.selected(in: defaults) == .lumi, "First launch should select Lumi")
    for style in [CatStyle.classic, .lumi] {
        style.save(in: defaults)
        try check(CatStyle.selected(in: defaults) == style, "Forgot selected cat")
    }
    let c = try canvas(200, 200)
    c.translateBy(x: 100, y: 145)
    c.scaleBy(x: 2, y: 2)
    let rgba = c.data!.assumingMemoryBound(to: UInt8.self)
    let origin = CGPoint(x: -300, y: 105)
    let frame = PetFrame(origin: origin, pose: Pose(), yaw: 0, lag: 0, gaze: 0, clip: "idle")
    let nap = PetFrame(origin: origin, pose: Rig.sample("sleep", 0), yaw: 0, lag: 0, gaze: 0, clip: "sleep")
    try check(nap.focus(on: .zero, scale: 1) == nil, "Eyes should rest while sleeping")
    func pupil(_ dx: Double) throws -> Double {
        let point = CGPoint(x: origin.x + dx * 0.5, y: origin.y + 19)
        let focus = frame.focus(on: point, scale: 0.5)
        try check(focus == CGPoint(x: dx, y: -38), "Bad pointer coordinate conversion")
        c.clear(CGRect(x: -50, y: -72.5, width: 100, height: 100))
        renderer.render(c, frame: frame, style: .lumi, bones: false, loud: 0, focus: focus)
        c.flush()
        // Measure the centroid of the dark pupil within the light iris.
        var sum = 0
        var count = 0
        for y in 69...74 {
            for x in 50...93 {
                let index = (y * 200 + x) * 4
                if rgba[index] < 30 && rgba[index + 3] > 220 {
                    sum += x
                    count += 1
                }
            }
        }
        try check(count > 0, "Missing pupil")
        return Double(sum) / Double(count)
    }
    let displacement = try pupil(100) - pupil(-100)
    try check(displacement > 5, "Pupils should follow pointer across both sides of the head")
    print("PASS  Default, saved cat, target coordinates and gaze")
}

private func tracking(_ hz: Int) throws {
    let m = Motion()
    let area = CGRect(x: -1440, y: -80, width: 1440, height: 900)
    let home = CGPoint(x: -1180, y: 350)
    var point = home
    var now = 100.0
    m.reset(at: home, time: now)
    var events = [String]()
    m.onAction = { events.append($0) }
    func step(_ vx: Double = 0, _ held: Bool = false) -> PetFrame {
        now += 1 / Double(hz)
        point.x += vx / Double(hz)
        return m.frame(time: now, target: point, region: area, scale: 1, pressed: held, toy: false)
    }
    var frame = step()
    for speed in [145.0, 710.0] {
        for _ in 0..<hz {
            let previous = frame
            frame = step(speed)
            let delta = abs(nearest(frame.yaw - previous.yaw))
            try check(delta < 0.64 && area.contains(frame.origin), "Heading jump or off-screen at \(hz) Hz")
        }
        try check(
            frame.clip == (speed < 500 ? "walk" : "run") && abs(frame.yaw - .pi / 2) < 0.01,
            "Wrong stride or heading at \(hz) Hz")
        try check((38...100).contains(point.x - frame.origin.x), "Lost pointer at \(hz) Hz")
    }
    var states = [String]()
    m.onClip = { _, clip in states.append(clip) }
    for _ in 0..<(10 * hz) { frame = step() }
    try check(
        Array(states.suffix(3)) == ["sit", "lie", "sleep"] && m.quiet && frame.pose.z > 0.8,
        "Missing nap transition, got \(states)")
    for _ in 0..<hz { frame = step(-190) }
    try check(!m.quiet && frame.clip == "walk" && frame.pose.z == 0, "Did not wake up")
    for _ in 0..<hz { frame = step(-248, true) }
    try check(frame.pose.feet[0].z > 40, "Did not extend paws on drag")
    // Feed the action the audio observer would dispatch. No access to the audio device.
    for i in 0..<hz {
        if i % (hz / 10) == 0 { m.trigger("meow", at: now) }
        frame = step()
    }
    try check(
        events == ["meow"] && frame.pose.open > 0.5 && frame.pose.message > 0.9,
        "Repeated volume events did not sustain a single call")
    for _ in 0..<(2 * hz) { frame = step() }
    try check(frame.clip != "meow" && frame.pose.message == 0, "Call failed to end")
    print("PASS  \(hz) Hz tracking, nap, wake, drag and repeated volume actions")
}

private func yarn(_ hz: Int) throws -> CGPoint {
    let rect = CGRect(x: -1440, y: -80, width: 1440, height: 900)
    var y = YarnPhysics()
    let dt = 1 / Double(hz)
    let center = CGPoint(x: rect.midX, y: rect.midY)
    y.place(center)
    y.begin(CGPoint(x: center.x + 4, y: center.y - 5), time: 1)
    y.move(CGPoint(x: -12, y: rect.maxY - 13), time: 1.04)
    try check(y.dragging && y.position.x == -16 && y.angle > 0, "Drag offset or rotation lost")
    y.release(time: 1.05, bounds: rect)
    try check(
        !y.dragging && y.velocity.x > 0 && y.velocity.x <= 1250 && y.velocity.y <= 1100, "Throw not limited")
    _ = y.tick(dt, time: 1.05 + dt, bounds: rect, pet: center)
    try check(
        y.velocity.x < 0 && y.velocity.y < 0 && y.position.x == -24 && y.position.y == rect.maxY - 24,
        "Ball did not rebound at the screen edge")
    y.place(center)
    y.begin(center, time: 2)
    y.release(time: 2, bounds: rect)
    var impacts = [YarnPhysics.Contact]()
    for i in 1...(hz * 4) {
        let pet = y.position
        let contact = y.tick(dt, time: 2 + Double(i) * dt, bounds: rect, pet: pet)
        if contact != .none { impacts.append(contact) }
    }
    try check(impacts == [.kick, .catchBall] && !y.active, "A kick should be followed by a two-paw catch")
    y.place(center)
    y.begin(center, time: 8)
    y.move(CGPoint(x: center.x - 80, y: center.y - 20), time: 8.1)
    y.release(time: 8.6, bounds: rect)
    try check(!y.active && y.chasingUntil == 0, "Stationary drop rolled away")
    y.place(center)
    y.begin(center, time: 10)
    y.release(time: 10, bounds: rect)
    y.cancelChase()
    for i in 1...hz {
        let pet = y.position
        let hit = y.tick(dt, time: 10 + Double(i) * dt, bounds: rect, pet: pet)
        try check(hit == .none, "Unexpected kick after cancel")
    }
    try check(y.position.x < center.x && y.position.y < center.y, "Click did not move the ball")
    return y.position
}

@main
private enum Checks {
    static func main() {
        do {
            let r = CatRenderer()
            try tracking(60)
            try tracking(120)
            let a = try yarn(60)
            let b = try yarn(120)
            try check(hypot(a.x - b.x, a.y - b.y) < 0.01, "Frame-rate dependent ball travel")
            print(
                "PASS  Yarn drag, release, edge bounce, single kick, catch, stationary drop, damping and cancellation"
            )
            try styles(r)
            for style in CatStyle.allCases { try drawChecks(r, style) }
        } catch {
            fputs("FAIL  \(error)\n", stderr)
            exit(1)
        }
    }
}
