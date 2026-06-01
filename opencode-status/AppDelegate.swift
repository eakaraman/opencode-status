import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let monitor = LogMonitor()
    private var hostingView: NSHostingView<StatusBarIconView>!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            let iconView = StatusBarIconView(monitor: monitor) { [weak self] width in
                self?.statusItem.length = width
                self?.hostingView?.frame = NSRect(x: 0, y: 0, width: width, height: NSStatusBar.system.thickness)
            }
            hostingView = NSHostingView(rootView: iconView)
            hostingView.frame = NSRect(x: 0, y: 0, width: 100, height: NSStatusBar.system.thickness)
            button.addSubview(hostingView)
            
            button.action = #selector(togglePopover)
            button.target = self
        }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 316, height: 240)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: StatusPopoverView(monitor: monitor)
        )

        monitor.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
