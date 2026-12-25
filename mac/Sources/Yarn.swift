import AppKit
import QuartzCore
import simd

// A panel without focus or keyboard status. Only the ball has a mouse target.
final class DesktopPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    init(edge: Double, interactive: Bool) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: edge, height: edge),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isMovable = false
        ignoresMouseEvents = !interactive
        becomesKeyOnlyIfNeeded = true
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [
            .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle, .canJoinAllApplications,
        ]
        animationBehavior = .none
        isRestorable = false
    }
}

struct YarnPhysics {
    var position = CGPoint.zero, velocity = CGPoint.zero
    private(set) var angle = 0.0
    private(set) var spin = simd_quatd(real: 1, imag: .zero)
    private(set) var compression = 0.0
    private var spring = 0.0
    private var contactAt = 0.0
    private var pending: Contact = .none
    private mutating func roll(_ dx: Double, _ dy: Double) {
        let distance = hypot(dx, dy)
        guard distance > 0.00001 else { return }
        let theta = distance / 19.5
        angle += theta
        let step = simd_quatd(angle: theta, axis: SIMD3(dy / distance, dx / distance, 0))
        spin = (step * spin).normalized
    }
    private mutating func impulse(_ amount: Double) {
        spring = amount
    }
    private mutating func ease(_ dt: Double) {
        // Closed-form damped spring, independent of display frequency.
        let decay = exp(-17 * dt)
        let a = compression
        let b = (spring + 17 * a) / 32
        let x = cos(32 * dt)
        let y = sin(32 * dt)
        compression = limit(decay * (a * x + b * y), -0.07, 0.14)
        spring = decay * 32 * (b * x - a * y) - 17 * compression
        if abs(compression) < 0.001 && abs(spring) < 0.04 {
            compression = 0
            spring = 0
        }
    }
    var dragging = false
    var chasingUntil = 0.0, lastTouch = 0.0
    private var first = CGPoint.zero, offset = CGPoint.zero
    private var moved = false
    private var kickAt = 0.0
    private var kickPending = false
    private var catchAt: Double?
    enum Contact { case none, kick, catchBall }
    var active: Bool {
        dragging || pending != .none || spring != 0 || compression != 0 || hypot(velocity.x, velocity.y) > 2
    }
    mutating func place(_ point: CGPoint) {
        position = point
        spring = 0
        compression = 0
        spin = simd_quatd(real: 1, imag: .zero)
        angle = 0
        velocity = .zero
        dragging = false
        cancelChase()
    }
    mutating func begin(_ point: CGPoint, time: Double) {
        first = point
        moved = false
        lastTouch = time
        velocity = .zero
        offset = CGPoint(x: position.x - point.x, y: position.y - point.y)
        dragging = true
        cancelChase()
    }
    mutating func move(_ point: CGPoint, time: Double) {
        guard dragging else { return }
        let dt = limit(time - lastTouch, 0.006, 0.08)
        let x = point.x + offset.x
        let y = point.y + offset.y
        if hypot(point.x - first.x, point.y - first.y) > 3 { moved = true }
        let fraction = blendRate(dt, 36)
        velocity.x += ((x - position.x) / dt - velocity.x) * fraction
        velocity.y += ((y - position.y) / dt - velocity.y) * fraction
        roll(x - position.x, y - position.y)
        position = CGPoint(x: x, y: y)
        lastTouch = time
    }
    mutating func release(time: Double, bounds: CGRect) {
        guard dragging else { return }
        dragging = false
        let safe = bounds.insetBy(dx: 24, dy: 24)
        position.x = limit(position.x, safe.minX, safe.maxX)
        position.y = limit(position.y, safe.minY, safe.maxY)
        if !moved {
            velocity = CGPoint(x: position.x < bounds.midX ? 605 : -605, y: position.y < bounds.midY ? 175 : -175)
        } else {
            let damping = exp(-max(0, time - lastTouch - 0.032) * 20)
            velocity.x = limit(velocity.x * damping, -1250, 1250)
            velocity.y = limit(velocity.y * damping, -1100, 1100)
        }
        // Drag, pause and release to put the toy down without another chase.
        if moved && time - lastTouch > 0.18 && hypot(velocity.x, velocity.y) < 42 {
            velocity = .zero
            return
        }
        kickPending = true
        impulse(3.6)
        kickAt = time + 0.19
        chasingUntil = time + 2.3
    }
    mutating func cancelChase() {
        kickPending = false
        pending = .none
        catchAt = nil
        chasingUntil = 0
    }
    mutating func tick(_ dt: Double, time: Double, bounds: CGRect, pet: CGPoint, scale: Double = 1) -> Contact {
        if dragging { return .none }
        let rect = bounds.insetBy(dx: 24, dy: 24)
        ease(dt)
        let decay = exp(-3.45 * dt)
        let old = position
        position.x += velocity.x * (1 - decay) / 3.45
        position.y += velocity.y * (1 - decay) / 3.45
        velocity.x *= decay
        velocity.y *= decay
        if position.x < rect.minX || position.x > rect.maxX {
            position.x = limit(position.x, rect.minX, rect.maxX)
            if (position.x == rect.maxX) == (velocity.x > 0) {
                impulse(min(6, abs(velocity.x) * 0.009))
                velocity.x *= -0.72
            }
        }
        if position.y < rect.minY || position.y > rect.maxY {
            position.y = limit(position.y, rect.minY, rect.maxY)
            if (position.y == rect.maxY) == (velocity.y > 0) {
                impulse(min(6, abs(velocity.y) * 0.009))
                velocity.y *= -0.72
            }
        }
        roll(position.x - old.x, position.y - old.y)
        if hypot(velocity.x, velocity.y) < 2 { velocity = .zero }
        guard time < chasingUntil else {
            pending = .none
            return .none
        }
        // Start the paw swing, then transfer momentum at Rig.swat's contact frame.
        if pending != .none {
            if time >= contactAt {
                if pending == .kick {
                    velocity.x = position.x < rect.midX ? 345 : -345
                    velocity.y = position.y < rect.midY ? 122 : -122
                    catchAt = time + 0.34
                    impulse(5.3)
                } else {
                    velocity = .zero
                    impulse(7)
                    chasingUntil = time + 0.36
                }
                pending = .none
            }
            return .none
        }
        let reach = 82 * max(1, scale)
        guard hypot(pet.x - position.x, pet.y - position.y) < reach else { return .none }
        if kickPending && time >= kickAt {
            kickPending = false
            pending = .kick
            contactAt = time + 0.33 * (Rig.duration["left"] ?? 0.42)
            return .kick
        }
        if let due = catchAt, time >= due {
            catchAt = nil
            pending = .catchBall
            contactAt = time + 0.33 * (Rig.duration["both"] ?? 0.52)
            return .catchBall
        }
        return .none
    }
}

final class YarnView: NSView {
    var onPress: ((CGPoint) -> Void)?, onMove: ((CGPoint) -> Void)?, onRelease: (() -> Void)?,
        onHide: (() -> Void)?
    var held = false
    var spin = simd_quatd(real: 1, imag: .zero)
    var press = 0.0
    var color = WoolColor.berry {
        didSet {
            if oldValue != color {
                texture = nil
                needsDisplay = true
            }
        }
    }
    private var texture: CGImage?
    private var rendered: simd_quatd?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var isFlipped: Bool { true }
    override func mouseDown(with event: NSEvent) {
        onPress?(event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation)
    }
    override func mouseDragged(with event: NSEvent) {
        onMove?(event.window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation)
    }
    override func mouseUp(with event: NSEvent) { onRelease?() }
    override func rightMouseDown(with event: NSEvent) { onHide?() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: held ? .closedHand : .openHand) }
    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.clear(bounds)
        c.saveGState()
        c.translateBy(x: bounds.midX, y: bounds.midY)
        if texture == nil || rendered == nil || abs(simd_dot(spin.vector, rendered!.vector)) < 0.999998 {
            texture = Wool.image(spin, color: color)
            rendered = spin
        }
        if let texture { Wool.draw(c, texture: texture, held: held, press: press) }
        c.restoreGState()
    }
}
