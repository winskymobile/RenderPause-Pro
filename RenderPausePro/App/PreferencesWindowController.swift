import AppKit
import SwiftUI

@MainActor
final class PreferencesWindowController: NSWindowController, NSWindowDelegate {
    private let model: UIAppModel

    init(controller: AppController) {
        model = UIAppModel(controller: controller)
        let hosting = NSHostingController(rootView: PreferencesView(model: model))
        let minSize = NSSize(width: 740, height: 500)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: minSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = BundleIdentity.appName
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isMovableByWindowBackground = true
        window.contentViewController = hosting
        window.initialFirstResponder = hosting.view
        window.minSize = minSize
        window.setContentSize(minSize)
        window.center()
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(resource: .forestSurface)
        super.init(window: window)
        window.delegate = self
        alignTrafficLights()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        model.refresh()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        alignTrafficLights()
    }

    /// Hide preferences (⌘W / red traffic light). The menu bar agent keeps running.
    func hideWindow() {
        window?.orderOut(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hideWindow()
        return false
    }

    func windowDidUpdate(_ notification: Notification) {
        alignTrafficLights()
    }

    func windowDidResize(_ notification: Notification) {
        alignTrafficLights()
    }

    /// Center the real AppKit controls in the 45 pt title row, including after a resize.
    private func alignTrafficLights() {
        guard let window, !window.styleMask.contains(.fullScreen) else { return }
        var x: CGFloat = 18
        for type: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = window.standardWindowButton(type), let container = button.superview else { continue }
            let y = container.bounds.height - (45 + button.bounds.height) / 2
            let origin = NSPoint(x: x, y: y.rounded())
            if button.frame.origin != origin {
                button.setFrameOrigin(origin)
            }
            x += max(20, button.bounds.width + 5)
        }
    }
}
