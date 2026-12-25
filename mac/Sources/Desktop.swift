import AppKit
import QuartzCore

extension PetFrame {
    // Screen coordinates point up, while the renderer starts at the paws and points down.
    func focus(on target: CGPoint, scale: Double) -> CGPoint? {
        guard clip != "sleep" && clip != "lie" else { return nil }
        return CGPoint(x: (target.x - origin.x) / scale, y: (origin.y - target.y) / scale)
    }
}

extension CatRenderer {
    func render(
        _ context: CGContext, frame: PetFrame, style: CatStyle, bones: Bool, loud: Double, focus: CGPoint?
    ) {
        let skeleton = Rig.solve(frame.pose, yaw: frame.yaw, tailLag: frame.lag, headTurn: frame.gaze)
        draw(context, pose: frame.pose, skeleton: skeleton, style: style, bones: bones, loud: loud, focus: focus)
    }
}

final class PetView: NSView {
    let renderer = CatRenderer()
    var state: PetFrame?
    var style = CatStyle.selected(in: .standard)
    var focus: CGPoint?
    var bones = false, loud = 0.5, scale = 0.83
    var drawTest: ((Double) -> Void)?
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext, let state = state else { return }
        let begin = CACurrentMediaTime()
        c.clear(bounds)
        c.saveGState()
        c.translateBy(x: bounds.midX, y: bounds.height - 53 * scale)
        c.scaleBy(x: scale, y: scale)
        renderer.render(c, frame: state, style: style, bones: bones, loud: loud, focus: focus)
        c.restoreGState()
        drawTest?(CACurrentMediaTime() - begin)
    }
}

final class Desktop: NSObject {
    let view = PetView(), ballView = YarnView(), threadView = ThreadView()
    let strand = DesktopPanel(edge: 128, interactive: false)
    private var sleepRate = false
    private var queuedTap: (name: String, at: Double)?
    private var yarnVisible = true
    private var lastSpin = 0.0
    let panel = DesktopPanel(edge: 200, interactive: false), ball = DesktopPanel(edge: 48, interactive: true)
    let sounds = CatSounds(), volume = VolumeWatcher(), motion = Motion()
    var physics = YarnPhysics()
    private let prefs = UserDefaults.standard
    private var display: CADisplayLink?
    private var monitor: Any?, localMonitor: Any?
    private var screen: NSScreen?, screens = [NSScreen]()
    private var lastTick = 0.0, lastPaint = 0.0, lastClick = 0.0
    private var buttonMask = 0, lastScroll = 0.0
    private var screenSleeping = false
    private var lastMouse = CGPoint.zero
    private var lastFrameOrigin = CGPoint(x: -1e5, y: -1e5)
    private var ballDrawPosition = CGPoint(x: -1e5, y: -1e5)
    private var isMenuOpen = false
    var volumeTest: ((Double, Bool) -> Void)?
    var frameTest: ((Double, PetFrame) -> Void)?
    var simulatedTarget: ((Double) -> CGPoint)?
    var paused = false { didSet { synchronizeVisibility() } }
    var style: CatStyle {
        get { view.style }
        set {
            view.style = newValue
            newValue.save(in: prefs)
            view.needsDisplay = true
        }
    }
    var enabledYarn: Bool {
        get { yarnVisible }
        set {
            yarnVisible = newValue
            prefs.set(newValue, forKey: "yarn")
            physics.cancelChase()
            synchronizeVisibility()
        }
    }
    var wool: WoolColor {
        get { ballView.color }
        set {
            ballView.color = newValue
            threadView.color = newValue
            prefs.set(newValue.rawValue, forKey: "wool")
            threadView.needsDisplay = true
        }
    }
    var reactsToVolume: Bool {
        get { prefs.object(forKey: "volume") == nil || prefs.bool(forKey: "volume") }
        set {
            prefs.set(newValue, forKey: "volume")
            if !newValue { sounds.stop("meow") }
        }
    }
    var effects: Bool {
        get { prefs.bool(forKey: "effects") }
        set {
            prefs.set(newValue, forKey: "effects")
            if !newValue { sounds.stop() }
        }
    }
    var soundGain: Double {
        get { sounds.gain }
        set {
            sounds.gain = newValue
            prefs.set(sounds.gain, forKey: "gain")
        }
    }
    var size: Double {
        get { view.scale }
        set {
            view.scale = limit(newValue, 0.52, 1.4)
            prefs.set(view.scale, forKey: "size")
            resizePet()
        }
    }
    private var active: Bool { !paused && !screenSleeping }
    private var now: Double { CACurrentMediaTime() }

    func start() {
        yarnVisible = prefs.object(forKey: "yarn") == nil || prefs.bool(forKey: "yarn")
        let color = WoolColor(rawValue: prefs.integer(forKey: "wool")) ?? .berry
        ballView.color = color
        threadView.color = color
        sounds.gain = prefs.object(forKey: "gain") == nil ? 0.65 : prefs.double(forKey: "gain")
        view.scale = prefs.object(forKey: "size") == nil ? 0.82 : limit(prefs.double(forKey: "size"), 0.52, 1.4)
        view.wantsLayer = true
        view.layerContentsRedrawPolicy = .onSetNeedsDisplay
        panel.contentView = view
        ball.contentView = ballView
        strand.contentView = threadView
        resizePet()
        ballView.onPress = { [weak self] pt in self?.grab(pt) }
        ballView.onMove = { [weak self] pt in self?.drag(pt) }
        ballView.onRelease = { [weak self] in self?.drop() }
        ballView.onHide = { [weak self] in self?.enabledYarn = false }
        motion.onAction = { [weak self] key in self?.playAction(key) }
        motion.onClip = { [weak self] old, new in
            guard let self else { return }
            if ["roll", "purr", "sleep"].contains(old) && new != old { self.sounds.stop(old) }
            if old == "pet" && new != "purr" { self.sounds.stop("purr") }
            if new == "pet" && self.effects { self.sounds.play("purr") }
            if old == "fall" && new != old { self.sounds.stop("fall") }
            if new == "sleep" && self.effects { self.sounds.play("sleep") }
        }
        volume.onChange = { [weak self] level, muted in self?.volumeChanged(level, muted) }
        volume.start()
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(
            self, selector: #selector(sleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(
            self, selector: #selector(wake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.addObserver(
            self, selector: #selector(refreshWindows), name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(displaysChanged), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
        screens = NSScreen.screens
        lastMouse = NSEvent.mouseLocation
        buttonMask = NSEvent.pressedMouseButtons
        resetBall(show: false)
        synchronizeVisibility()
        let mask: NSEvent.EventTypeMask = [.scrollWheel, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        monitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in self?.handle(event) }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            if event.window !== self?.ball { self?.handle(event) }
            return event
        }
    }
    func stop() {
        display?.invalidate()
        display = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        volume.stop()
        sounds.stop()
        panel.orderOut(nil)
        ball.orderOut(nil)
        strand.orderOut(nil)
    }
    private func resizePet() {
        let edge = ceil(223 * view.scale)
        panel.setContentSize(NSSize(width: edge, height: edge))
        lastFrameOrigin.x = -1e5
    }
    private func findScreen(_ p: CGPoint) -> NSScreen? {
        screens.first { $0.frame.contains(p) } ?? screen ?? screens.first
    }
    private func link(_ monitor: NSScreen) {
        display?.invalidate()
        screen = monitor
        let d = monitor.displayLink(target: self, selector: #selector(tick(_:)))
        sleepRate = false
        let hz = Float(max(1, monitor.maximumFramesPerSecond))
        d.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, hz), maximum: hz, preferred: hz)
        display = d
        d.add(to: .main, forMode: .common)
    }
    // Releasing the high-refresh-rate request during sleep saves battery. A moving
    // pointer, button, menu gesture or volume change wakes the display link.
    private func setResting(_ quiet: Bool) {
        guard quiet != sleepRate, let display, let screen else { return }
        sleepRate = quiet
        let hz = Float(max(1, screen.maximumFramesPerSecond))
        let top = quiet ? min(30, hz) : hz
        display.preferredFrameRateRange = CAFrameRateRange(
            minimum: min(quiet ? 15 : 60, top), maximum: top, preferred: top)
    }
    @objc func displaysChanged() {
        screens = NSScreen.screens
        screen = nil
        if let s = findScreen(NSEvent.mouseLocation) {
            link(s)
            display?.isPaused = !active
        }
        if !screens.contains(where: { $0.frame.contains(physics.position) }) { resetBall(show: false) }
    }
    @objc func sleep() {
        screenSleeping = true
        synchronizeVisibility()
    }
    @objc func wake() {
        screenSleeping = false
        displaysChanged()
        synchronizeVisibility()
    }
    @objc func refreshWindows() {
        guard active else { return }
        panel.orderFrontRegardless()
        if enabledYarn {
            strand.orderFrontRegardless()
            ball.orderFrontRegardless()
        }
    }
    private func synchronizeVisibility() {
        display?.isPaused = !active
        if !active {
            queuedTap = nil
            ballView.held = false
            sounds.stop()
            panel.orderOut(nil)
            ball.orderOut(nil)
            strand.orderOut(nil)
            physics.place(physics.position)
            return
        }
        if display == nil, let s = findScreen(NSEvent.mouseLocation) { link(s) }
        setResting(false)
        motion.reset(at: NSEvent.mouseLocation, time: now)
        lastTick = now
        lastPaint = 0
        if enabledYarn {
            paintBall(force: true)
        } else {
            ball.orderOut(nil)
            strand.orderOut(nil)
            physics.place(physics.position)
        }
        refreshWindows()
    }
    func menu(_ open: Bool) { isMenuOpen = open }
    private func playAction(_ name: String) {
        setResting(false)
        queuedTap = nil
        guard effects else { return }
        switch name {
        case "left", "right", "both": queuedTap = (name, now + 0.33 * (Rig.duration[name] ?? 0.42))
        case "roll", "purr", "fall": sounds.play(name)
        case "stretch": sounds.play("rub")
        default: break
        }
    }
    func volumeChanged(_ level: Double, _ muted: Bool) {
        guard active, reactsToVolume else { return }
        volumeTest?(level, muted)
        view.loud = muted ? 0 : limit(level)
        motion.trigger("meow", at: now)
        if muted || level < 0.001 { sounds.stop("meow") } else { sounds.play("meow", strength: max(0.12, level)) }
    }
    func perform(_ action: String) {
        if paused { paused = false }
        if action == "meow" {
            let v = volume.read()
            view.loud = v?.level ?? 0.55
            if v?.muted != true { sounds.play("meow", strength: max(0.1, view.loud)) }
        }
        motion.trigger(action, at: now)
    }
    private func handle(_ event: NSEvent) {
        guard active, !isMenuOpen, simulatedTarget == nil else { return }
        if event.type == .scrollWheel {
            if physics.dragging || event.momentumPhase != [] || now - lastScroll < 0.046 { return }
            guard abs(event.scrollingDeltaY) + abs(event.scrollingDeltaX) > 0.4 else { return }
            lastScroll = now
            motion.trigger(
                "roll", at: now, sign: event.scrollingDeltaY != 0 ? event.scrollingDeltaY : event.scrollingDeltaX)
        } else if event.buttonNumber < 3 {
            clicked(event.buttonNumber)
        }
    }
    private func clicked(_ button: Int) {
        guard !physics.dragging && now - lastClick > 0.037 else { return }
        lastClick = now
        physics.cancelChase()
        motion.trigger(["left", "right", "both"][button], at: now)
    }
    func resetBall(show: Bool = true) {
        guard let r = findScreen(NSEvent.mouseLocation)?.visibleFrame else { return }
        physics.place(CGPoint(x: r.maxX - 83, y: r.minY + 83))
        threadView.thread.reset(physics.position)
        if show { enabledYarn = true }
        ballDrawPosition = .zero
        paintBall(force: true)
    }
    func grab(_ p: CGPoint) {
        setResting(false)
        queuedTap = nil
        physics.begin(p, time: now)
        ballView.held = true
        ball.invalidateCursorRects(for: ballView)
        paintBall(force: true)
        if effects { sounds.play("rub") }
    }
    func drag(_ p: CGPoint) {
        physics.move(p, time: now)
        // Coalesce high polling-rate drag events at the display link.
    }
    func drop() {
        guard physics.dragging else { return }
        let bounds = findScreen(physics.position)?.visibleFrame ?? .zero
        physics.release(time: now, bounds: bounds)
        ballView.held = false
        ball.invalidateCursorRects(for: ballView)
        paintBall(force: true)
        if effects { sounds.play("drop") }
    }
    private func paintBall(force: Bool = false, dt: Double = 1 / 120) {
        let p = physics.position
        let moved = force || hypot(p.x - ballDrawPosition.x, p.y - ballDrawPosition.y) > 0.16
        let changed = abs(physics.compression - ballView.press) > 0.001 || ballView.held != physics.dragging
        if moved || changed || threadView.thread.busy {
            if moved {
                ballDrawPosition = p
                ball.setFrameOrigin(CGPoint(x: p.x - 24, y: p.y - 24))
                strand.setFrameOrigin(CGPoint(x: p.x - 64, y: p.y - 64))
            }
            if moved || changed || abs(physics.angle - lastSpin) > 0.008 {
                ballView.spin = physics.spin
                lastSpin = physics.angle
                ballView.press = physics.compression
                ballView.held = physics.dragging
                ballView.needsDisplay = true
            }
            threadView.held = physics.dragging
            threadView.press = physics.compression
            threadView.thread.update(at: p, dt: dt, bounds: findScreen(p)?.visibleFrame ?? .zero)
            threadView.needsDisplay = true
        }
    }
    @objc private func tick(_ sender: CADisplayLink) {
        guard active else { return }
        let t = now
        let dt = limit(t - lastTick, 0.001, 0.055)
        lastTick = t
        let mouse = simulatedTarget?(t) ?? NSEvent.mouseLocation
        let mask = NSEvent.pressedMouseButtons
        let down = mask & ~buttonMask
        buttonMask = mask
        if simulatedTarget == nil && physics.dragging && mask & 1 == 0 && t - physics.lastTouch > 0.18 { drop() }
        if down != 0 && !isMenuOpen && simulatedTarget == nil && !(enabledYarn && ball.frame.contains(mouse)) {
            for b in 0..<3 where down & (1 << b) != 0 { clicked(b) }
        }
        let left = mask & 1 != 0 && !isMenuOpen
        if enabledYarn && (physics.active || physics.chasingUntil > t), let s = findScreen(physics.position) {
            switch physics.tick(dt, time: t, bounds: s.visibleFrame, pet: motion.anchor, scale: view.scale) {
            case .kick: motion.trigger("left", at: t)
            case .catchBall: motion.trigger("both", at: t)
            case .none: break
            }
        }
        if enabledYarn { paintBall(dt: dt) }
        let toy = enabledYarn && (physics.dragging || physics.chasingUntil > t)
        if let tap = queuedTap, t >= tap.at {
            if effects && motion.clip == tap.name {
                sounds.play(tap.name == "both" ? "pats" : "pat", pitch: tap.name == "right" ? 1.11 : 1)
            }
            queuedTap = nil
        }
        setResting(
            motion.quiet && !left && !toy && mouse == lastMouse && simulatedTarget == nil && !physics.active)
        if !left && !toy && mouse == lastMouse && simulatedTarget == nil && motion.idle
            && t - lastPaint < (motion.quiet ? 0.06 : 0.030)
        {
            return
        }
        lastMouse = mouse
        lastPaint = t
        let target = toy ? physics.position : mouse
        guard let s = findScreen(target) else { return }
        if screen !== s { link(s) }
        let frame = motion.frame(
            time: t, target: target, region: s.frame, scale: view.scale, pressed: left, toy: toy)
        view.focus = frame.focus(on: target, scale: view.scale)
        view.state = frame
        let grid = s.backingScaleFactor
        let px = ((frame.origin.x - panel.frame.width * 0.5) * grid).rounded() / grid
        let py = ((frame.origin.y - 53 * view.scale) * grid).rounded() / grid
        let origin = CGPoint(x: px, y: py)
        if origin != lastFrameOrigin {
            panel.setFrameOrigin(origin)
            lastFrameOrigin = origin
        }
        view.needsDisplay = true
        frameTest?(t, frame)
    }
}
