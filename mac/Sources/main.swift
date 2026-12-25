import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var desktop: Desktop!
    var tray: Tray!
    func applicationDidFinishLaunching(_ notification: Notification) {
        desktop = Desktop()
        tray = Tray(desktop)
        desktop.start()
        #if LIVE_TEST
            LiveProbe.run(desktop, tray)
        #endif
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        tray?.open()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { desktop?.stop() }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
