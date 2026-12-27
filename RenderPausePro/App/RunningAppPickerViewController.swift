import AppKit
import SwiftUI

@MainActor
final class RunningAppPickerViewController: NSViewController {
    private weak var controller: AppController?
    private let onDone: () -> Void

    init(controller: AppController, onDone: @escaping () -> Void) {
        self.controller = controller
        self.onDone = onDone
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let existing = Set(controller?.ruleStore.rules.map(\.bundleID) ?? [])
        let apps = NSWorkspace.shared.runningApplications.filter { app in
            guard app.activationPolicy == .regular, let id = app.bundleIdentifier else { return false }
            return id != BundleIdentity.bundleID && !existing.contains(id)
        }.sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }

        let choices = apps.map { app in
            RunningAppChoice(name: app.localizedName ?? app.bundleIdentifier ?? "?",
                             icon: app.bundleURL.map { NSWorkspace.shared.icon(forFile: $0.path) })
        }
        let panel = RunningAppPicker(choices: choices, add: { [weak self] index in
            guard let self, let controller, apps.indices.contains(index) else { return }
            _ = controller.addRuleFromRunningApp(apps[index])
            finish()
        }, cancel: { [weak self] in self?.finish() })

        let hosting = NSHostingView(rootView: panel)
        preferredContentSize = NSSize(width: 440, height: 400)
        hosting.setFrameSize(preferredContentSize)
        view = hosting
    }

    private func finish() {
        if let sheet = view.window, let parent = sheet.sheetParent {
            parent.endSheet(sheet)
        } else if let window = view.window, NSApp.modalWindow == window {
            NSApp.stopModal()
        } else {
            presentingViewController?.dismiss(self)
        }
        onDone()
    }
}

struct RunningAppChoice {
    let name: String
    let icon: NSImage?
}

struct RunningAppPicker: View {
    let choices: [RunningAppChoice]
    let add: (Int) -> Void
    let cancel: () -> Void
    @State private var selection: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("选择要添加的应用")
                .font(.system(size: 16.5, weight: .semibold))
                .frame(height: 24)
            Text("仅显示当前运行中、尚未加入名单的普通应用。")
                .font(.system(size: 12.5))
                .foregroundStyle(Color(.forestSecondary))
                .frame(height: 18)
                .padding(.top, 4)
            list.padding(.top, 11)
            HStack(spacing: 10) {
                Spacer()
                Button("取消", action: cancel)
                    .buttonStyle(ForestButtonStyle(primary: false))
                    .frame(width: 74)
                    .keyboardShortcut(.cancelAction)
                Button("添加") {
                    if let selection { add(selection) }
                }
                .buttonStyle(ForestButtonStyle())
                .frame(width: 74)
                .keyboardShortcut(.defaultAction)
                .disabled(selection == nil)
            }
            .padding(.top, 16)
        }
        .padding([.horizontal, .top], 20)
        .padding(.bottom, 17)
        .frame(width: 440, height: 400)
        .foregroundStyle(Color(.forestText))
        .background(Color(.forestSurface))
    }

    private var list: some View {
        let empty = choices.isEmpty
        let outline = RoundedRectangle(cornerRadius: 11)
        return ZStack {
            if empty {
                VStack(spacing: 10) {
                    Image(.forestInbox)
                    Text("暂无可添加的应用").font(.system(size: 12.5))
                }
                .foregroundStyle(Color(.forestSecondary))
            } else {
                RunningAppTable(choices: choices, selection: $selection, add: add)
                    .padding(4)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 260)
        .background(Color(.forestTint), in: outline)
        .overlay {
            outline.stroke(Color(empty ? .forestStroke : .forestFocus), lineWidth: empty ? 0.75 : 1.5)
                .allowsHitTesting(false)
        }
    }
}

/// Keep AppKit selection, scrolling, type-to-select, and double-click behavior.
private struct RunningAppTable: NSViewRepresentable {
    let choices: [RunningAppChoice]
    @Binding var selection: Int?
    let add: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let table = PickerTableView()
        let column = NSTableColumn(identifier: .init("application"))
        column.title = "应用"
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.style = .plain
        table.headerView = nil
        table.backgroundColor = .clear
        table.intercellSpacing = .zero
        table.rowHeight = 36
        table.autoresizingMask = [.width]
        table.focusRingType = .none
        table.allowsMultipleSelection = false
        table.delegate = context.coordinator
        table.dataSource = context.coordinator
        table.target = context.coordinator
        table.doubleAction = #selector(Coordinator.doubleClick(_:))
        table.setAccessibilityLabel("运行中的应用")

        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 392, height: 252))
        scroll.automaticallyAdjustsContentInsets = false
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = table
        table.sizeLastColumnToFit()
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        private let list: RunningAppTable

        init(_ list: RunningAppTable) { self.list = list }

        func numberOfRows(in tableView: NSTableView) -> Int { list.choices.count }

        func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String? {
            list.choices[row].name
        }

        func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
            PickerRow()
        }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            let id = NSUserInterfaceItemIdentifier("choice")
            let cell = tableView.makeView(withIdentifier: id, owner: nil) as? PickerCell ?? PickerCell()
            cell.identifier = id
            cell.configure(list.choices[row])
            return cell
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard let table = notification.object as? NSTableView else { return }
            list.selection = table.selectedRow >= 0 ? table.selectedRow : nil
        }

        @objc func doubleClick(_ table: NSTableView) {
            guard list.choices.indices.contains(table.clickedRow) else { return }
            list.add(table.clickedRow)
        }
    }
}

private final class PickerTableView: NSTableView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        window.initialFirstResponder = self
        window.makeFirstResponder(self)
    }
}

private final class PickerRow: NSTableRowView {
    override var interiorBackgroundStyle: NSView.BackgroundStyle { isSelected ? .emphasized : .normal }

    override func drawSelection(in dirtyRect: NSRect) {
        NSColor(resource: .forestAccent).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
    }
}

private final class PickerCell: NSTableCellView {
    private let icon = NSImageView()
    private let name = NSTextField(labelWithString: "")
    private let check = NSImageView(image: NSImage(resource: .forestSelected))

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        icon.imageScaling = .scaleProportionallyUpOrDown
        name.lineBreakMode = .byTruncatingTail
        name.font = .systemFont(ofSize: 13)
        check.contentTintColor = NSColor(resource: .forestOnAccent)
        addSubview(icon)
        addSubview(name)
        addSubview(check)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func configure(_ choice: RunningAppChoice) {
        icon.image = choice.icon
        name.stringValue = choice.name
        toolTip = choice.name
        updateSelection()
    }

    override var backgroundStyle: NSView.BackgroundStyle {
        didSet { updateSelection() }
    }

    private func updateSelection() {
        check.isHidden = backgroundStyle != .emphasized
        check.cell?.backgroundStyle = .normal
        name.textColor = NSColor(resource: check.isHidden ? .forestText : .forestOnAccent)
    }

    override func layout() {
        super.layout()
        icon.frame = NSRect(x: 7, y: (bounds.height - 29) / 2, width: 29, height: 29)
        name.frame = NSRect(x: 43, y: (bounds.height - 17) / 2, width: max(0, bounds.width - 76), height: 17)
        check.frame = NSRect(x: bounds.width - 25, y: (bounds.height - 15) / 2, width: 15, height: 15)
    }
}
