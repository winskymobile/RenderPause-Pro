import AppKit
import Combine
import Foundation
import SwiftUI

/// Preferences and the status menu both describe each rule independently of the master switch.
enum RuleStatus: String {
    case monitoring = "监控中"
    case notRunning = "未运行"
    case hidden = "已隐藏"
    case disabled = "已关闭"

    init(rule: AppRule, session: WatchState, isRunning: Bool) {
        if !rule.enabled {
            self = .disabled
        } else if session == .optimized {
            self = .hidden
        } else {
            self = isRunning ? .monitoring : .notRunning
        }
    }

    var labelOpacity: Double { self == .notRunning ? 0.65 : 1 }
}

/// Thin UI-facing model so SwiftUI views refresh when stores change.
@MainActor
final class UIAppModel: ObservableObject {
    let controller: AppController

    @Published private(set) var rules: [AppRule] = []
    @Published private(set) var settings: AppSettings = .default
    @Published private(set) var logEntries: [LogEntry] = []
    @Published private(set) var accessibilityTrusted: Bool = false
    @Published private(set) var todayOptimizeCount: Int = 0
    /// Per-rule session state for prefs list (mirrors menu bar).
    @Published private(set) var ruleStatuses: [String: RuleStatus] = [:]
    @Published var selectedRuleIDs: Set<String> = []

    private var refreshTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(controller: AppController) {
        self.controller = controller
        bind()
        refresh()
        // Lightweight poll for AX status + session-driven menu parity while prefs open.
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshLight() }
        }
        if let refreshTimer {
            RunLoop.main.add(refreshTimer, forMode: .common)
        }
    }

    deinit {
        refreshTimer?.invalidate()
    }

    private func bind() {
        controller.ruleStore.onChange = { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
        controller.settingsStore.onChange = { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
        controller.actionLog.onChange = { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
        // Forward update service changes into this ObservableObject.
        controller.updateService.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in self?.objectWillChange.send() }
        }.store(in: &cancellables)
    }

    func refresh() {
        rules = controller.ruleStore.rules
        settings = controller.settingsStore.settings
        logEntries = Array(controller.actionLog.entries.prefix(80))
        refreshLight()
    }

    func refreshLight() {
        let trusted = PermissionGate.isAccessibilityTrusted()
        let count = controller.actionLog.todayOptimizeCount()
        if accessibilityTrusted != trusted { accessibilityTrusted = trusted }
        if todayOptimizeCount != count { todayOptimizeCount = count }
        refreshRuleStatuses()
    }

    // Take one snapshot per refresh, even for a long roster.
    static func runningBundleIDs() -> Set<String> {
        Set(NSWorkspace.shared.runningApplications.compactMap { $0.isTerminated ? nil : $0.bundleIdentifier })
    }

    private func refreshRuleStatuses() {
        let running = Self.runningBundleIDs()
        var map: [String: RuleStatus] = [:]
        for rule in controller.ruleStore.rules {
            let session = controller.sessionStore.state(for: rule.bundleID)
            map[rule.bundleID] = RuleStatus(rule: rule, session: session, isRunning: running.contains(rule.bundleID))
        }
        if ruleStatuses != map { ruleStatuses = map }
    }

    func status(for rule: AppRule) -> RuleStatus {
        ruleStatuses[rule.bundleID] ?? (rule.enabled ? .notRunning : .disabled)
    }

    // MARK: - Actions

    func setMonitoring(_ enabled: Bool) {
        controller.settingsStore.update { $0.monitoringEnabled = enabled }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LaunchAtLogin.setEnabled(enabled)
            controller.settingsStore.update { $0.launchAtLogin = enabled }
        } catch {
            // Re-sync UI to actual state
            refresh()
            LoginFailureView.present(message: error.localizedDescription)
        }
    }

    // MARK: - Updates

    var updatePhase: UpdateService.Phase { controller.updateService.phase }
    var updateStatusText: String { controller.updateService.statusText }
    var updateButtonTitle: String { controller.updateService.buttonTitle }
    var updateButtonEnabled: Bool { controller.updateService.isButtonEnabled }

    func performUpdatePrimaryAction() {
        controller.updateService.primaryAction()
    }

    func setBackgroundSeconds(_ value: TimeInterval) {
        controller.settingsStore.update { $0.backgroundSeconds = value }
    }

    func setOptimizeAction(_ action: OptimizeAction) {
        controller.settingsStore.update { $0.optimizeAction = action }
    }

    func openAccessibilitySettings() {
        PermissionGate.openAccessibilitySettings()
        refreshLight()
    }

    /// Prompt for Accessibility trust (or open settings if prompt unavailable).
    func requestAccessibilityAuthorization() {
        _ = PermissionGate.isAccessibilityTrusted(prompt: true)
        PermissionGate.openAccessibilitySettings()
        refreshLight()
    }

    func addRunningApps() {
        let picker = RunningAppPickerViewController(controller: controller) { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
        let host = preferredHostWindow()
        if let host {
            host.contentViewController?.presentAsSheet(picker)
        } else {
            let win = NSWindow(contentViewController: picker)
            win.title = "添加运行中的应用"
            win.styleMask = [.titled, .closable]
            win.setContentSize(NSSize(width: 440, height: 400))
            win.center()
            NSApp.runModal(for: win)
            win.close()
            refresh()
        }
    }

    private func preferredHostWindow() -> NSWindow? {
        if let key = NSApp.keyWindow, key.contentViewController != nil { return key }
        return NSApp.windows.first {
            $0.title.contains("偏好设置") || $0.title.contains("欢迎")
        }
    }

    func removeSelectedRules() {
        for id in selectedRuleIDs {
            controller.ruleStore.remove(bundleID: id)
        }
        selectedRuleIDs.removeAll()
        refresh()
    }

    func removeRule(bundleID: String) {
        controller.ruleStore.remove(bundleID: bundleID)
        selectedRuleIDs.remove(bundleID)
        refresh()
    }

    func setRuleEnabled(bundleID: String, enabled: Bool) {
        controller.ruleStore.setEnabled(bundleID: bundleID, enabled: enabled)
    }

    func setRuleAction(bundleID: String, action: OptimizeAction) {
        guard var rule = controller.ruleStore.rule(for: bundleID) else { return }
        rule.action = action
        _ = controller.ruleStore.upsert(rule)
    }

    func restoreAll() {
        controller.restoreAll(reason: "manual")
        refresh()
    }

    func finishOnboarding() {
        controller.settingsStore.update { $0.hasCompletedOnboarding = true }
        if controller.settingsStore.settings.launchAtLogin {
            try? LaunchAtLogin.setEnabled(true)
        }
        controller.closeOnboarding()
    }

    static func appIcon(for bundleID: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }
}
