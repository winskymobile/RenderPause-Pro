import AppKit
import SwiftUI

enum MenuBarCommand: Equatable {
    case monitor, rule(String), add, preferences, accessibility, quit
}

/// Keep only the data that can change a visible menu item. Polling the engine
/// does not need to recreate the views or load app icons every second.
struct MenuBarState: Equatable {
    struct Entry: Equatable {
        let rule: AppRule
        let status: RuleStatus
    }

    let monitoring: Bool
    let seconds: Int
    let count: Int
    let entries: [Entry]
    let needsPermission: Bool

    init(monitoring: Bool, seconds: Int, count: Int, rules: [AppRule], sessions: SessionStore,
         runningBundleIDs: Set<String>, needsPermission: Bool) {
        self.monitoring = monitoring
        self.seconds = seconds
        self.count = count
        self.needsPermission = needsPermission
        entries = rules.prefix(8).map { rule in
            let status = RuleStatus(rule: rule, session: sessions.state(for: rule.bundleID),
                                    isRunning: runningBundleIDs.contains(rule.bundleID))
            return Entry(rule: rule, status: status)
        }
    }

    var title: String { monitoring ? "已开启监控" : "已暂停监控" }
    var summary: String {
        monitoring ? "后台 \(seconds) 秒  ·  今日 \(count) 次" : "今日 \(count) 次  ·  恢复后继续优化"
    }
}

@MainActor
final class MenuBarMenu: NSMenu {
    static let width: CGFloat = 288
    var onCommand: ((MenuBarCommand) -> Void)?
    private var displayed: MenuBarState?

    func update(_ state: MenuBarState) {
        guard displayed != state else { return }
        displayed = state
        removeAllItems()

        addStatic(height: 70, title: "\(state.title)，\(state.summary)") {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.title)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(height: 21)
                Text(state.summary)
                    .font(.system(size: 11.5))
                    .frame(height: 16)
            }
            .foregroundStyle(Color(.forestText))
            .padding(.leading, 18)
            .padding(.bottom, 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(ForestScene(placement: .menu, monitoring: state.monitoring))
        }
        space(6)
        command(.monitor, title: state.monitoring ? "暂停监控" : "恢复监控",
                image: Image(state.monitoring ? .forestPause : .forestResume), height: 34)
        divider()
        caption("应用名单", height: 25, weight: .medium)
        if state.entries.isEmpty {
            caption("名单为空，可点下方添加", height: 43, weight: .regular)
        } else {
            for entry in state.entries {
                let rule = entry.rule
                let icon = UIAppModel.appIcon(for: rule.bundleID)
                command(.rule(rule.bundleID), title: rule.displayName, image: Image(nsImage: icon),
                        status: entry.status, height: 33)
            }
        }
        space(7)
        command(.add, title: "添加应用", image: Image(.forestPlus))
        divider()
        command(.preferences, title: "打开 RenderPause Pro", image: Image(.forestWindow), shortcut: "⌘,")
        if state.needsPermission {
            command(.accessibility, title: "授权辅助功能…", image: Image(systemName: "hand.raised"))
        }
        command(.quit, title: "退出", image: Image(.forestPower), shortcut: "⌘Q")

        // A custom item view does not handle the key equivalent itself.
        shortcut(",", command: .preferences)
        shortcut("q", command: .quit)
    }

    private func addStatic<Content: View>(height: CGFloat, title: String = "", @ViewBuilder content: () -> Content) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        let view = NSHostingView(rootView: content().background(Color(.forestMenu)))
        view.sizingOptions = []
        view.autoresizingMask = [.width]
        view.setFrameSize(NSSize(width: Self.width, height: height))
        item.view = view
        addItem(item)
    }

    private func divider() {
        addStatic(height: 11) {
            Color(.forestLine).frame(height: 0.7)
                .padding(.horizontal, 15)
                .frame(maxHeight: .infinity)
        }
    }

    private func space(_ height: CGFloat) {
        addStatic(height: height) { Color.clear }
    }

    private func caption(_ text: String, height: CGFloat, weight: Font.Weight) {
        addStatic(height: height, title: text) {
            Text(text)
                .font(.system(size: 12, weight: weight))
                .foregroundStyle(Color(.forestSecondary))
                .padding(.leading, 18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func command(_ command: MenuBarCommand, title: String, image: Image, shortcut: String = "",
                         status: RuleStatus? = nil, height: CGFloat = 32) {
        let row = MenuBarRow(command: command, title: title, image: image, shortcut: shortcut, status: status)
        let view = MenuBarRowView(rootView: row)
        view.sizingOptions = []
        // AppKit can widen the menu for a long application name or larger system type.
        view.autoresizingMask = [.width]
        view.setFrameSize(NSSize(width: Self.width, height: height))
        let item = NSMenuItem(title: title, action: #selector(invoke(_:)), keyEquivalent: "")
        if let status {
            item.setAccessibilityLabel("\(title)，\(status.rawValue)")
            item.toolTip = title
        }
        item.representedObject = command
        item.target = self
        item.view = view
        addItem(item)
    }

    private func shortcut(_ key: String, command: MenuBarCommand) {
        let item = NSMenuItem(title: "", action: #selector(invoke(_:)), keyEquivalent: key)
        item.isHidden = true
        item.allowsKeyEquivalentWhenHidden = true
        item.representedObject = command
        item.target = self
        addItem(item)
    }

    @objc private func invoke(_ sender: NSMenuItem) {
        guard let command = sender.representedObject as? MenuBarCommand else { return }
        onCommand?(command)
    }
}

struct MenuBarRow: View {
    let command: MenuBarCommand
    let title: String
    let image: Image
    let shortcut: String
    let status: RuleStatus?
    var highlighted = false

    private var primary: Color { Color(highlighted ? .forestOnAccent : .forestText) }
    private var secondary: Color { Color(highlighted ? .forestOnAccent : .forestSecondary) }
    private var action: Color { Color(highlighted ? .forestOnAccent : .forestAction) }

    var body: some View {
        HStack(spacing: 8) {
            if let status {
                Image(.forestMenuCheck)
                    .frame(width: 14)
                    .foregroundStyle(action)
                    .opacity(status == .disabled ? 0 : 1)
                image.resizable().interpolation(.high)
                    .frame(width: 22, height: 22)
                    .opacity(status == .disabled ? 0.65 : 1)
                Text(title)
                    .foregroundStyle(status == .disabled ? secondary : primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(status.rawValue)
                    .font(.system(size: 12))
                    .foregroundStyle(secondary)
                    .opacity(status.labelOpacity)
            } else {
                image.resizable().scaledToFit()
                    .frame(width: 16, height: 16)
                    .foregroundStyle(command == .add || command == .monitor ? action : secondary)
                    .padding(.trailing, 5)
                Text(title)
                    .fontWeight(command == .monitor ? .medium : .regular)
                    .foregroundStyle(command == .add ? action : primary)
                Spacer(minLength: 0)
                if !shortcut.isEmpty {
                    Text(shortcut)
                        .font(.system(size: 12))
                        .foregroundStyle(secondary)
                }
            }
        }
        .font(.system(size: 13))
        .lineLimit(1)
        .padding(.leading, status == nil ? 12 : 11)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(highlighted ? Color(.forestAccent) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 6)
        .background(Color(.forestMenu))
        .accessibilityElement(children: .combine)
    }
}

/// AppKit owns menu tracking. Both mouse and keyboard invoke the same NSMenuItem action.
final class MenuBarRowView: NSHostingView<MenuBarRow> {
    private var tracking: NSTrackingArea?

    func setHighlighted(_ highlighted: Bool) {
        guard rootView.highlighted != highlighted else { return }
        rootView.highlighted = highlighted
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func mouseEntered(with event: NSEvent) { setHighlighted(true) }
    override func mouseExited(with event: NSEvent) { setHighlighted(false) }
    override func mouseDown(with event: NSEvent) { setHighlighted(true) }

    override func mouseUp(with event: NSEvent) {
        setHighlighted(false)
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        activate()
    }

    override func accessibilityPerformPress() -> Bool {
        activate()
    }

    @discardableResult
    private func activate() -> Bool {
        guard let item = enclosingMenuItem, let menu = item.menu else { return false }
        let index = menu.index(of: item)
        guard index >= 0 else { return false }
        menu.cancelTracking()
        menu.performActionForItem(at: index)
        return true
    }
}
