import AVFAudio
import AppKit
import QuartzCore

// Synthesizes input inside the test app only. Does not move the cursor or post global events.
enum LiveProbe {
    static func run(_ d: Desktop, _ tray: Tray) {
        var start = CACurrentMediaTime()
        func later(_ t: Double, _ call: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + t, execute: call)
        }
        let r = NSScreen.main!.visibleFrame
        let center = CGPoint(x: r.maxX - 265, y: r.minY + 185)
        var samples = [Double]()
        var intervals = [Double]()
        var actual = [Double]()
        var last = 0.0
        var hits = 0
        var catches = 0
        var starts = 0
        var calls = 0
        var meowing = 0
        var issues = [String]()
        var prior = ""
        func check(_ ok: Bool, _ label: String) {
            print(ok ? "PASS" : "FAIL", label, String(format: "%.3f", CACurrentMediaTime() - start))
            if !ok { issues.append(label) }
            fflush(stdout)
        }
        func event(_ kind: NSEvent.EventType, _ pt: CGPoint) {
            let p = d.ball.convertPoint(fromScreen: pt)
            let e = NSEvent.mouseEvent(
                with: kind, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: d.ball.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            d.ball.sendEvent(e)
        }
        func snapshot(_ view: NSView, _ name: String) {
            if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(
                    to: URL(fileURLWithPath: "build/" + name + ".png"))
            }
        }
        d.sounds.gain = 0.22
        d.simulatedTarget = { time in
            let t = time - start
            return CGPoint(x: center.x + 105 * sin(t * 4.7), y: center.y + 49 * cos(t * 5.1))
        }
        d.volumeTest = { l, m in
            print("HAL", l, m)
            calls += 1
        }
        d.sounds.onPlayback = { name, ok in
            print("AVAudioPlayer", name, ok)
            if ok && name == "meow" { starts += 1 }
        }
        d.frameTest = { time, frame in
            if prior != frame.clip {
                print("frame", time - start, frame.clip)
                prior = frame.clip
            }
            if frame.clip == "left" { hits += 1 }
            if frame.clip == "both" { catches += 1 }
            if frame.clip == "meow" { meowing += 1 }
            if time - start > 0.32 {
                if last > 0 { intervals.append(time - last) }
                last = time
            }
        }
        d.view.drawTest = { cost in
            if CACurrentMediaTime() - start > 0.32 {
                samples.append(cost)
                actual.append(CACurrentMediaTime())
            }
        }
        later(0.12) {
            check(
                d.panel.isVisible && d.ball.isVisible && d.panel.ignoresMouseEvents && !d.ball.ignoresMouseEvents
                    && !d.ball.canBecomeKey, "two transparent panels with separate hit testing")
            check(tray.status.isVisible && tray.status.button?.image != nil, "status icon")
            tray.menuWillOpen(tray.menu)
            check(
                tray.menu.item(withTitle: "官网与使用说明") != nil && tray.menu.item(withTitle: "请喝咖啡") != nil,
                "website links")
            if let cats = tray.menu.item(withTitle: "切换猫咪")?.submenu {
                check(cats.items.map(\.title) == CatStyle.allCases.map(\.title), "cat picker")
                for style in [CatStyle.classic, .lumi] {
                    let index = cats.indexOfItem(withTitle: style.title)
                    guard index >= 0 else { continue }
                    cats.performActionForItem(at: index)
                    check(
                        d.style == style && tray.header.style == style
                            && CatStyle.selected(in: .standard) == style
                            && cats.items.filter { $0.state == .on }.map(\.title) == [style.title],
                        "selection, header and saved cat " + style.name)
                }
            } else {
                check(false, "missing cat picker")
            }
            if let folder = Bundle.main.resourceURL?.appendingPathComponent("audio"),
                let urls = try? FileManager.default.contentsOfDirectory(
                    at: folder, includingPropertiesForKeys: nil)
            {
                check(
                    urls.count == 14
                        && urls.allSatisfy { ((try? AVAudioPlayer(contentsOf: $0))?.duration ?? 0) > 0 },
                    "all bundled sounds decode")
            } else {
                check(false, "audio directory")
            }
            if let sizes = tray.menu.item(withTitle: "宠物大小")?.submenu {
                for (i, scale) in [0.58, 0.82, 1.04, 1.28].enumerated() {
                    sizes.performActionForItem(at: i)
                    check(abs(d.size - scale) < 0.001, "size " + String(scale))
                }
                sizes.performActionForItem(at: 1)
            } else {
                check(false, "size menu")
            }
            if let colors = tray.menu.items.first(where: { $0.title == "毛线球颜色" })?.submenu {
                for dye in WoolColor.allCases {
                    colors.performActionForItem(at: dye.rawValue)
                    check(d.ballView.color == dye && d.threadView.color == dye, dye.name)
                }
                colors.performActionForItem(at: 0)
            } else {
                check(false, "color menu")
            }
            check(d.strand.isVisible && d.strand.ignoresMouseEvents, "loose end passes clicks through")
            tray.menuDidClose(tray.menu)
            snapshot(tray.header, "header")
            snapshot(d.ballView, "ball")
            d.paused = true
            check(!d.panel.isVisible && !d.ball.isVisible, "pause")
            d.paused = false
            check(d.panel.isVisible && d.ball.isVisible, "resume")
            // NSMenu.performActionForItem deliberately animates each selection.
            // Time the full gesture sequence from the end of menu verification.
            start = CACurrentMediaTime()
            runGestures()
        }
        func runGestures() {
            later(0.45) {
                let p = d.physics.position
                event(.leftMouseDown, p)
                check(d.physics.dragging, "click begins")
                event(.leftMouseUp, p)
                check(
                    !d.physics.dragging && hypot(d.physics.velocity.x, d.physics.velocity.y) > 100,
                    "click rolls ball"
                )
            }
            later(1.59) {
                check(
                    hits > 0 && catches > 0 && d.physics.velocity == .zero,
                    "pet chased, swatted and caught with both paws")
                let p = d.physics.position
                event(.leftMouseDown, p)
                let q = CGPoint(x: p.x - 70, y: p.y + 45)
                event(.leftMouseDragged, q)
                check(hypot(q.x - d.physics.position.x, q.y - d.physics.position.y) < 1.5, "drag position")
                event(.leftMouseUp, q)
                check(!d.physics.dragging && hypot(d.physics.velocity.x, d.physics.velocity.y) > 350, "flick")
            }
            later(2.36) {
                let capture = d.view.drawTest
                d.view.drawTest = nil
                snapshot(d.view, "panel")
                d.view.drawTest = capture
                event(.rightMouseDown, d.physics.position)
                check(!d.ball.isVisible && !d.strand.isVisible && !d.enabledYarn, "right-click hides")
                if let i = tray.menu.items.firstIndex(where: { $0.title == "把毛线球放到鼠标旁" }) {
                    tray.menu.performActionForItem(at: i)
                }
                check(d.ball.isVisible && d.enabledYarn, "menu summons")
                d.resetBall()
                event(.leftMouseDown, d.physics.position)
                event(.leftMouseDragged, CGPoint(x: r.maxX + 39, y: r.maxY + 60))
            }
            later(2.72) {
                check(d.physics.dragging, "stationary hold remains captured")
                event(.leftMouseUp, d.physics.position)
                check(
                    d.physics.position.x <= r.maxX - 24 && d.physics.position.y <= r.maxY - 24,
                    "stationary placement clamped")
                d.resetBall()
            }
            later(3.00) {
                d.simulatedTarget = { _ in center }
                d.perform("pounce")
            }
            later(3.27) {
                check(d.motion.clip == "pounce", "preview pounce")
            }
            later(4.05) { d.perform("pet") }
            later(4.44) {
                check(d.motion.clip == "pet", "preview pet")
                d.simulatedTarget = { t in CGPoint(x: center.x + 84 * sin(6 * t), y: center.y + 50 * cos(4 * t)) }
            }
            later(5.8) {
                func describe(_ name: String, _ times: [Double]) {
                    let c = times.sorted()
                    if !c.isEmpty {
                        print(
                            name, c.count, "mean_ms", 1000 * c.reduce(0, +) / Double(c.count), "p95_ms",
                            1000 * c[Int(Double(c.count) * 0.95)], "max_ms", 1000 * c.last!)
                    }
                }
                describe("tick", intervals)
                describe("draw", samples)
                if actual.count > 2 {
                    print(
                        "draws/second", Double(actual.count - 1) / (actual.last! - actual.first!), "screen_max",
                        NSScreen.main!.maximumFramesPerSecond)
                }
                check(samples.count > 200 && intervals.count > 200, "display-link and view draws")
                if CommandLine.arguments.contains("--volume") {
                    check(calls >= 2 && starts >= 1 && meowing > 0, "volume callbacks, audio and meow frames")
                }
                print(
                    "HAL events", calls, "playbacks", starts, "meow frames", meowing, "swat frames", hits,
                    "failures",
                    issues)
                fflush(stdout)
                NSApp.terminate(nil)
            }
        }
    }
}
