import AppKit

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private weak var controller: AppController?
    private let menu = MenuBarMenu(title: BundleIdentity.appName)

    init(controller: AppController) {
        self.controller = controller
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        if let button = statusItem.button {
            button.image = Self.statusItemImage()
            button.toolTip = BundleIdentity.appName
        }
        menu.delegate = self
        menu.autoenablesItems = false
        menu.minimumWidth = MenuBarMenu.width
        menu.onCommand = { [weak self] command in self?.perform(command) }
        statusItem.menu = menu
        reload()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        reload()
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        for candidate in menu.items {
            (candidate.view as? MenuBarRowView)?.setHighlighted(candidate === item)
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        self.menu(menu, willHighlight: nil)
    }

    func reload() {
        guard let controller else { return }
        let settings = controller.settingsStore.settings
        menu.update(MenuBarState(
            monitoring: settings.monitoringEnabled,
            seconds: Int(settings.backgroundSeconds),
            count: controller.actionLog.todayOptimizeCount(),
            rules: controller.ruleStore.rules,
            sessions: controller.sessionStore,
            runningBundleIDs: UIAppModel.runningBundleIDs(),
            needsPermission: FeatureFlags.allowMinimizeMode && settings.optimizeAction == .minimize
                && !PermissionGate.isAccessibilityTrusted()
        ))
    }

    private func perform(_ command: MenuBarCommand) {
        guard let controller else { return }
        switch command {
        case .monitor:
            controller.settingsStore.update { $0.monitoringEnabled.toggle() }
            reload()
        case .rule(let bundleID):
            guard let rule = controller.ruleStore.rule(for: bundleID) else { return }
            controller.ruleStore.setEnabled(bundleID: bundleID, enabled: !rule.enabled)
            reload()
        case .add:
            controller.presentAddRunningAppsPicker()
        case .preferences:
            controller.showPreferences()
        case .accessibility:
            _ = PermissionGate.isAccessibilityTrusted(prompt: true)
            PermissionGate.openAccessibilitySettings()
        case .quit:
            NSApp.terminate(nil)
        }
    }

    /// Menu bar template icon from `MenuBarIcon`.
    private static func statusItemImage() -> NSImage {
        let pointSize = NSSize(width: 18, height: 18)
        let candidates: [NSImage?] = [
            Bundle.main.image(forResource: "MenuBarIcon"),
            NSImage(named: "MenuBarIcon"),
            {
                guard let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "tiff")
                        ?? Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png")
                else { return nil }
                return NSImage(contentsOf: url)
            }()
        ]
        if let source = candidates.compactMap({ $0 }).first {
            let image = NSImage(size: pointSize)
            image.addRepresentations(source.representations)
            image.size = pointSize
            image.isTemplate = true
            return image
        }
        let symbol = NSImage(
            systemSymbolName: "pause.rectangle",
            accessibilityDescription: "RenderPause Pro"
        ) ?? NSImage()
        symbol.isTemplate = true
        return symbol
    }
}
