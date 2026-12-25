import AppKit
import ServiceManagement

// A non-interactive header keeps all controls standard keyboard-accessible menu items.
final class MenuHeader: NSView {
    let renderer = CatRenderer()
    var style = CatStyle.lumi {
        didSet { needsDisplay = true }
    }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState()
        c.translateBy(x: 36, y: 48)
        c.scaleBy(x: 0.40, y: 0.40)
        let pose = Rig.sample("sit", 0.09)
        renderer.draw(c, pose: pose, skeleton: Rig.solve(pose, yaw: 0.22), style: style, bones: false, loud: 0)
        c.restoreGState()
        let title = "\(style.name)   InkyPaw" as NSString
        let tip = (style == .lumi ? "移动鼠标，看看 Lumi 的眼睛" : "坐下后，轻轻划过墨团的头顶") as NSString
        title.draw(
            at: CGPoint(x: 66, y: 10),
            withAttributes: [
                .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.labelColor,
            ])
        tip.draw(
            at: CGPoint(x: 66, y: 33),
            withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
    }
}

final class Tray: NSObject, NSMenuDelegate {
    let desktop: Desktop
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    let header = MenuHeader(frame: NSRect(x: 0, y: 0, width: 242, height: 59))
    static let homepage = "https://inkypaw.ragcodes.com/"
    private var actions = [Int: () -> Void]()
    private var labels = [String: NSMenuItem]()
    private let sizes = [0.58, 0.82, 1.04, 1.28]
    private let gains = [0.0, 0.35, 0.65, 1.0]

    init(_ d: Desktop) {
        desktop = d
        super.init()
        status.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "InkyPaw")
        menu.delegate = self
        menu.autoenablesItems = false
        let panel = NSMenuItem()
        panel.view = header
        menu.addItem(panel)
        submenu("切换猫咪", "cat.fill") { m in
            for style in CatStyle.allCases {
                item(style.title, key: style.rawValue, in: m) { [weak self] in
                    d.style = style
                    self?.refreshCat()
                }
                m.items.last?.image = NSImage(size: NSSize(width: 24, height: 24), flipped: true) {
                    [renderer = header.renderer] _ in
                    guard let c = NSGraphicsContext.current?.cgContext else { return false }
                    let pose = Rig.sample("sit", 0.1)
                    c.saveGState()
                    c.translateBy(x: 12, y: 21)
                    c.scaleBy(x: 0.22, y: 0.22)
                    renderer.draw(
                        c, pose: pose, skeleton: Rig.solve(pose, yaw: 0), style: style, bones: false, loud: 0)
                    c.restoreGState()
                    return true
                }
            }
        }
        refreshCat()
        submenu("宠物大小", "arrow.up.left.and.arrow.down.right") { m in
            for (i, size) in sizes.enumerated() {
                item(["迷你", "标准", "大号", "超大"][i], key: "size" + String(i), in: m) { d.size = size }
            }
        }
        menu.addItem(.separator())
        item("调节系统音量时叫一声", key: "volume") { d.reactsToVolume.toggle() }
        item("点击、翻滚和呼噜音效", key: "effects") { d.effects.toggle() }
        submenu("叫声音量", "speaker.wave.2") { m in
            for (i, gain) in gains.enumerated() {
                item(["静音", "轻柔", "标准", "响亮"][i], key: "gain" + String(i), in: m) { d.soundGain = gain }
            }
        }
        item("试听叫声", symbol: "waveform") { d.perform("meow") }
        menu.addItem(.separator())
        item("显示毛线球", key: "ball") { d.enabledYarn.toggle() }
        submenu("毛线球颜色", "circle.hexagongrid.fill") { m in
            for dye in WoolColor.allCases {
                item(dye.name, key: "wool" + String(dye.rawValue), in: m) { d.wool = dye }
                m.items.last?.image = NSImage(size: NSSize(width: 22, height: 22), flipped: true) { _ in
                    guard let c = NSGraphicsContext.current?.cgContext else { return false }
                    c.saveGState()
                    c.translateBy(x: 11, y: 11)
                    c.scaleBy(x: 0.48, y: 0.48)
                    Wool.draw(c, texture: Wool.image(YarnPhysics().spin, color: dye, pixels: 64), held: false)
                    c.restoreGState()
                    return true
                }
            }
        }
        item("把毛线球放到鼠标旁", symbol: "figure.play") { [weak self] in self?.summon() }
        submenu("演示动作", "sparkles") { m in
            for (title, id) in [
                ("蓄力飞扑", "pounce"), ("摸头撒娇", "pet"),
                ("拍左爪", "left"), ("拍右爪", "right"), ("双爪", "both"), ("打滚", "roll"), ("开心转圈", "purr"),
                ("转晕摔倒", "fall"), ("伸懒腰", "stretch"), ("打盹", "sleep"), ("伸腰醒来", "wake"), ("加载中", "loading"),
            ] {
                item(title, in: m) { d.perform(id) }
            }
            m.addItem(.separator())
            item("显示骨架", key: "bones", in: m) { d.view.bones.toggle() }
        }
        menu.addItem(.separator())
        item("登录时自动打开", key: "login") { [weak self] in self?.toggleLogin() }
        item("暂停并隐藏", key: "pause", symbol: "pause.circle") { d.paused.toggle() }
        menu.addItem(.separator())
        item("官网与使用说明", symbol: "globe") { NSWorkspace.shared.open(URL(string: Tray.homepage)!) }
        item("请喝咖啡", symbol: "cup.and.saucer") {
            NSWorkspace.shared.open(URL(string: Tray.homepage + "#coffee")!)
        }
        item("退出 InkyPaw", symbol: "power") { NSApp.terminate(nil) }
        status.menu = menu
    }
    private func item(
        _ title: String, key: String = "", symbol: String = "", in list: NSMenu? = nil,
        action: @escaping () -> Void
    ) {
        let it = NSMenuItem(title: title, action: #selector(run(_:)), keyEquivalent: "")
        it.target = self
        it.tag = actions.count
        actions[it.tag] = action
        if !key.isEmpty { labels[key] = it }
        if !symbol.isEmpty { it.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        (list ?? menu).addItem(it)
    }
    private func submenu(_ title: String, _ symbol: String, build: (NSMenu) -> Void) {
        let sub = NSMenu(title: title)
        sub.autoenablesItems = false
        let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        it.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        it.submenu = sub
        menu.addItem(it)
        build(sub)
    }
    private func summon() {
        if desktop.paused { desktop.paused = false }
        desktop.enabledYarn = true
        let p = NSEvent.mouseLocation
        let r = NSScreen.screens.first { $0.frame.contains(p) }?.visibleFrame ?? .zero
        desktop.physics.place(
            CGPoint(x: limit(p.x - 99, r.minX + 35, r.maxX - 35), y: limit(p.y - 60, r.minY + 35, r.maxY - 35)))
        desktop.physics.chasingUntil = CACurrentMediaTime() + 1.3
    }
    private func toggleLogin() {
        do {
            switch SMAppService.mainApp.status {
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            case .enabled: try SMAppService.mainApp.unregister()
            default: try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "未能更新登录项"
            alert.runModal()
        }
    }
    @objc private func run(_ item: NSMenuItem) { actions[item.tag]?() }
    private func refreshCat() {
        header.style = desktop.style
        status.button?.toolTip = "\(desktop.style.name) · InkyPaw"
        for style in CatStyle.allCases {
            labels[style.rawValue]?.state = desktop.style == style ? .on : .off
        }
    }
    func menuWillOpen(_ menu: NSMenu) {
        desktop.menu(true)
        refreshCat()
        func checked(_ key: String, _ on: Bool) { labels[key]?.state = on ? .on : .off }
        checked("ball", desktop.enabledYarn)
        for dye in WoolColor.allCases { checked("wool" + String(dye.rawValue), desktop.wool == dye) }
        checked("volume", desktop.reactsToVolume)
        checked("effects", desktop.effects)
        checked("login", SMAppService.mainApp.status == .enabled)
        checked("bones", desktop.view.bones)
        labels["pause"]?.title = desktop.paused ? "继续显示宠物" : "暂停并隐藏"
        labels["pause"]?.image = NSImage(
            systemSymbolName: desktop.paused ? "play.circle" : "pause.circle", accessibilityDescription: nil)
        for (i, s) in sizes.enumerated() { checked("size" + String(i), abs(desktop.size - s) < 0.001) }
        for (i, g) in gains.enumerated() { checked("gain" + String(i), abs(desktop.soundGain - g) < 0.001) }
    }
    func menuDidClose(_ menu: NSMenu) { desktop.menu(false) }
    // Finder can reopen the menu even if the notch has hidden this status item.
    func open() {
        let location = NSEvent.mouseLocation
        menu.popUp(positioning: nil, at: location, in: nil)
    }
}
