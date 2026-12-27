import AppKit
import SwiftUI
import XCTest
@testable import RenderPausePro

final class ForestUITests: XCTestCase {
    private func rules(_ count: Int) -> [AppRule] {
        (0..<count).map { AppRule.makeNew(bundleID: "local.sample.\($0)", displayName: "App \($0)") }
    }

    func testPerAppStatusIsIndependentOfGlobalPause() {
        var rule = rules(1)[0]
        XCTAssertEqual(RuleStatus(rule: rule, session: .watched, isRunning: true), .monitoring)
        XCTAssertEqual(RuleStatus(rule: rule, session: .paused, isRunning: true), .monitoring)
        XCTAssertEqual(RuleStatus(rule: rule, session: .optimized, isRunning: true), .hidden)
        rule.enabled = false
        XCTAssertEqual(RuleStatus(rule: rule, session: .optimized, isRunning: true), .disabled)
        XCTAssertEqual(RuleStatus(rule: rule, session: .watched, isRunning: true), .disabled)
    }

    func testStoppedAppsKeepTheExistingStatusPriorities() {
        var rule = rules(1)[0]
        XCTAssertEqual(RuleStatus(rule: rule, session: .watched, isRunning: false), .notRunning)
        XCTAssertEqual(RuleStatus(rule: rule, session: .paused, isRunning: false), .notRunning)
        XCTAssertEqual(RuleStatus(rule: rule, session: .optimized, isRunning: false), .hidden)
        XCTAssertEqual(RuleStatus.notRunning.labelOpacity, 0.65)
        rule.enabled = false
        XCTAssertEqual(RuleStatus(rule: rule, session: .watched, isRunning: false), .disabled)
        XCTAssertEqual(RuleStatus(rule: rule, session: .optimized, isRunning: false), .disabled)
    }

    func testMenuRefreshesWhenAnAppStartsOrExitsWithoutARuleChange() {
        let apps = rules(1)
        let sessions = SessionStore()
        func snapshot(_ running: Set<String>) -> MenuBarState {
            MenuBarState(monitoring: true, seconds: 30, count: 0, rules: apps, sessions: sessions,
                         runningBundleIDs: running, needsPermission: false)
        }
        let stopped = snapshot([])
        let running = snapshot([apps[0].bundleID])
        XCTAssertEqual(running.title, "已开启监控")
        XCTAssertEqual(stopped.entries.first?.status, .notRunning)
        XCTAssertEqual(running.entries.first?.status, .monitoring)
        XCTAssertNotEqual(stopped, running)
        XCTAssertEqual(snapshot(["unrelated.app"]), stopped)
    }

    func testMenuKeepsFirstEightRulesAndSessionStates() {
        var apps = rules(13)
        apps[2].enabled = false
        let sessions = SessionStore()
        sessions.set(apps[1].bundleID, .optimized)
        let state = MenuBarState(monitoring: false, seconds: 45, count: 12, rules: apps,
                                 sessions: sessions, runningBundleIDs: [apps[0].bundleID], needsPermission: false)
        XCTAssertEqual(state.entries.map(\.rule), Array(apps.prefix(8)))
        XCTAssertEqual(state.entries.prefix(4).map(\.status), [.monitoring, .hidden, .disabled, .notRunning])
        XCTAssertEqual(state.title, "已暂停监控")
        XCTAssertTrue(state.summary.contains("今日 12 次"))
        XCTAssertFalse(state.summary.contains("45 秒"))
    }

    @MainActor
    func testMenuCommandsAndKeyboardEquivalents() async throws {
        let menu = MenuBarMenu(title: "Test")
        menu.autoenablesItems = false
        var invoked: [MenuBarCommand] = []
        menu.onCommand = { invoked.append($0) }
        let state = MenuBarState(monitoring: true, seconds: 45, count: 9, rules: rules(1),
                                 sessions: SessionStore(), runningBundleIDs: [], needsPermission: false)
        menu.update(state)
        let firstItem = menu.items.first
        menu.update(state)
        XCTAssertTrue(menu.items.first === firstItem)
        XCTAssertEqual(state.summary, "后台 45 秒  ·  今日 9 次")
        for title in ["暂停监控", "App 0", "添加应用", "打开 RenderPause Pro", "退出"] {
            let item = try XCTUnwrap(menu.item(withTitle: title))
            menu.performActionForItem(at: menu.index(of: item))
        }
        XCTAssertEqual(invoked, [.monitor, .rule("local.sample.0"), .add, .preferences, .quit])
        XCTAssertNil(menu.item(withTitle: "授权辅助功能…"))

        invoked.removeAll()
        for (key, code) in [(",", UInt16(43)), ("q", UInt16(12))] {
            let event = try XCTUnwrap(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 1,
                windowNumber: 0, context: nil, characters: key, charactersIgnoringModifiers: key,
                isARepeat: false, keyCode: code
            ))
            XCTAssertTrue(menu.performKeyEquivalent(with: event))
        }
        XCTAssertEqual(invoked, [.preferences, .quit])
    }

    @MainActor
    func testEmptyAndPausedMenuStillAllowsAddingAndResuming() async {
        let menu = MenuBarMenu(title: "Test")
        menu.autoenablesItems = false
        menu.update(MenuBarState(monitoring: false, seconds: 30, count: 0, rules: [],
                                 sessions: SessionStore(), runningBundleIDs: [], needsPermission: true))
        let buttons = menu.items.filter { !$0.isHidden && $0.isEnabled }
        XCTAssertEqual(buttons.map(\.title), ["恢复监控", "添加应用", "打开 RenderPause Pro", "授权辅助功能…", "退出"])
    }

    func testActivityKeepsDurationsAndExplainsFailures() {
        func display(_ event: String, _ reason: String) -> ActivityPresentation {
            ActivityPresentation(LogEntry(bundleID: "example", displayName: "App", event: event, reason: reason))
        }
        XCTAssertEqual(display("optimized", "background+31s").reason, "+31s")
        XCTAssertEqual(display("optimized", "already_hidden").reason, "已隐藏")
        XCTAssertEqual(display("restored", "activated").reason, "激活")
        XCTAssertEqual(display("error", "ax_not_trusted").reason, "需授权")
        XCTAssertEqual(display("error", "hide_failed").reason, "隐藏失败")
        XCTAssertEqual(display("error", "unfamiliar").reason, "unfamiliar")
    }

    func testUpdatePresentationRetainsVersionAndErrorDetails() {
        let url = URL(fileURLWithPath: "/sample.zip")
        let release = UpdateService.UpdateRelease(version: .init(major: 1, minor: 2, patch: 0),
                                                  tagName: "v1.2.0", zipURL: url, shaURL: nil, htmlURL: nil)
        let variants: [(UpdateService.Phase, String, String)] = [
            (.idle, "", "软件更新"),
            (.checking, "检查中…", "软件更新"),
            (.upToDate, "已是最新版本", "已是最新版本"),
            (.available(release), "发现 v1.2.0", "发现 v1.2.0"),
            (.downloading, "下载中…", "正在下载更新"),
            (.ready(localURL: url, release: release), "已下载 v1.2.0", "已下载 v1.2.0"),
            (.failed("网络不可用"), "网络不可用", "网络不可用")
        ]
        for (phase, status, title) in variants {
            let result = UpdatePresentation(phase: phase, status: status)
            XCTAssertEqual(result.title, title)
            XCTAssertEqual(result.failed, phase == .failed("网络不可用"))
        }
    }

    @MainActor
    func testVectorScenesAndTemplateIconsAreInTheBundle() async {
        for image in [NSImage(resource: .forestActive), NSImage(resource: .forestPaused)] {
            XCTAssertEqual(image.size, NSSize(width: 740, height: 132))
            XCTAssertFalse(image.isTemplate)
        }
        XCTAssertTrue(NSImage(resource: .forestCheck).isTemplate)
        XCTAssertTrue(NSImage(resource: .forestWarning).isTemplate)
    }

    @MainActor
    func testLongPickerStartsFocusedButUnselectedAndFitsItsScrollView() async throws {
        let choices = (0..<14).map { RunningAppChoice(name: "App \($0)", icon: nil) }
        let picker = RunningAppPicker(choices: choices, add: { _ in XCTFail("Unexpected add") }, cancel: {})
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 400),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: picker)
        window.layoutIfNeeded()
        let table = try XCTUnwrap(window.initialFirstResponder as? NSTableView)
        let scroll = try XCTUnwrap(table.enclosingScrollView)
        XCTAssertEqual(table.numberOfRows, 14)
        XCTAssertEqual(table.selectedRow, -1)
        XCTAssertFalse(table.allowsMultipleSelection)
        XCTAssertEqual(scroll.contentSize.height, 7 * table.rowHeight)
        XCTAssertEqual(table.bounds.width, scroll.contentSize.width, accuracy: 1)
        XCTAssertEqual(table.rect(ofRow: 13).maxY, table.bounds.height, accuracy: 1)
    }

    @MainActor
    func testPickerSizeAndLoginMessageWrapping() async {
        let picker = NSHostingView(rootView: RunningAppPicker(choices: [], add: { _ in }, cancel: {}))
        XCTAssertEqual(picker.fittingSize, NSSize(width: 440, height: 400))
        let short = NSHostingView(rootView: LoginFailureView(message: "请稍后重试。", dismiss: {}))
        let detail = String(repeating: "系统未能保存更改。", count: 10)
        let long = NSHostingView(rootView: LoginFailureView(message: detail, dismiss: {}))
        XCTAssertEqual(short.fittingSize.width, 310)
        XCTAssertEqual(long.fittingSize.width, short.fittingSize.width)
        XCTAssertGreaterThan(long.fittingSize.height, short.fittingSize.height)
    }
}
