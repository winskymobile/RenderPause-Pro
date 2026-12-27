import SwiftUI

struct GeneralSettings: View {
    @ObservedObject var model: UIAppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("通用")
                .font(.system(size: 14, weight: .semibold))
                .frame(height: 22)
            row {
                Image(.forestPower).foregroundStyle(Color(.forestSecondary))
                Text("登录时启动")
                Spacer()
                Toggle("登录时启动", isOn: Binding(
                    get: { model.settings.launchAtLogin },
                    set: model.setLaunchAtLogin
                ))
                .toggleStyle(ForestToggleStyle(kind: .login))
            }
            row {
                Image(.forestTimer).foregroundStyle(Color(.forestSecondary))
                Text("触发时间")
                Spacer()
                TriggerTimeControl(seconds: Binding(
                    get: { model.settings.backgroundSeconds },
                    set: model.setBackgroundSeconds
                ))
            }
            if FeatureFlags.allowMinimizeMode {
                optimizeOptions
            }
            row(last: true) {
                UpdateRow(phase: model.updatePhase, status: model.updateStatusText,
                          buttonTitle: model.updateButtonTitle, enabled: model.updateButtonEnabled,
                          action: model.performUpdatePrimaryAction)
            }
        }
    }

    private func row<Content: View>(last: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 8, content: content)
            .font(.system(size: 13, weight: .medium))
            .frame(height: 37)
            .overlay(alignment: .bottom) {
                if !last {
                    Color(.forestLine).frame(height: 0.7)
                }
            }
    }

    @ViewBuilder private var optimizeOptions: some View {
        row {
            Text("隐藏模式")
            Spacer()
            Picker("隐藏模式", selection: Binding(
                get: { model.settings.optimizeAction },
                set: model.setOptimizeAction
            )) {
                ForEach(OptimizeAction.allCases, id: \.self) { action in
                    Text(action.titleZH).tag(action)
                }
            }
            .labelsHidden()
            .pickerStyle(.radioGroup)
            .horizontalRadioGroupLayout()
        }
        if model.settings.optimizeAction == .minimize {
            row {
                Text("最小化辅助功能")
                Spacer()
                if model.accessibilityTrusted {
                    Text("已授权").foregroundStyle(Color(.forestSecondary))
                } else {
                    Button("去授权", action: model.requestAccessibilityAuthorization)
                        .buttonStyle(ForestLinkStyle())
                }
            }
        }
    }
}

private struct TriggerTimeControl: View {
    @Binding var seconds: TimeInterval
    @FocusState private var editing: Bool

    var body: some View {
        HStack(spacing: 0) {
            stepButton(increasing: false)
            HStack(spacing: 2) {
                TextField("触发时间（秒）", value: $seconds, format: .number)
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .focused($editing)
                    .frame(width: 30)
                Text("秒")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(.forestSecondary))
            }
            .frame(width: 50)
            .overlay(alignment: .leading) { divider }
            .overlay(alignment: .trailing) { divider }
            stepButton(increasing: true)
        }
        .frame(height: 26)
        .background(Color(.forestCard), in: RoundedRectangle(cornerRadius: 7))
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(Color(editing ? .forestFocus : .forestStroke), lineWidth: editing ? 1.5 : 0.75)
                .allowsHitTesting(false)
        }
        .help("触发时间可设为 5 到 600 秒")
    }

    private var divider: some View {
        Color(.forestLine).frame(width: 0.7, height: 16)
    }

    private func stepButton(increasing: Bool) -> some View {
        let range = AppSettings.backgroundRange
        let disabled = increasing ? seconds >= range.upperBound : seconds <= range.lowerBound
        return Button {
            editing = false
            seconds += increasing ? 5 : -5
        } label: {
            Image(increasing ? .forestIncrement : .forestMinus)
                .frame(width: 25, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(increasing ? "增加 5 秒" : "减少 5 秒")
    }
}

private struct UpdateRow: View {
    let phase: UpdateService.Phase
    let status: String
    let buttonTitle: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        let presentation = UpdatePresentation(phase: phase, status: status)
        Image(presentation.icon)
            .foregroundStyle(Color(presentation.failed ? .forestDanger : .forestSecondary))
        Text(presentation.title)
            .font(presentation.isDefault ? .system(size: 13, weight: .medium) : .system(size: 12))
            .foregroundStyle(presentation.textColor)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(status.isEmpty ? "软件更新" : status)
        Button(buttonTitle, action: action)
            .buttonStyle(ForestLinkStyle())
            .fixedSize()
            .disabled(!enabled)
    }
}

/// Preserve the service's version and failure messages alongside the action.
struct UpdatePresentation {
    let icon: ImageResource
    let title: String
    var isDefault = false
    var failed = false

    var textColor: Color {
        if failed { return Color(.forestDanger) }
        return Color(isDefault ? .forestText : .forestSecondary)
    }

    init(phase: UpdateService.Phase, status: String) {
        switch phase {
        case .idle, .checking:
            icon = phase == .idle ? .forestUpdate : .forestWait
            title = "软件更新"
            isDefault = true
        case .upToDate:
            icon = .forestUpdate
            title = status
        case .available:
            icon = .forestDownload
            title = status
        case .downloading:
            icon = .forestWait
            title = "正在下载更新"
        case .ready:
            icon = .forestBox
            title = status
        case .failed:
            icon = .forestRetry
            title = status
            failed = true
        }
    }
}

/// A login-item failure is still app-modal. Allow the system's localized
/// explanation to grow vertically instead of clipping it to the sample copy.
struct LoginFailureView: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image(.forestWarning)
                .foregroundStyle(Color(.forestDanger))
                .accessibilityHidden(true)
            Text("无法更新登录项")
                .font(.system(size: 16.5, weight: .semibold))
                .foregroundStyle(Color(.forestText))
                .frame(height: 24)
                .padding(.top, 12)
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(Color(.forestSecondary))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 18)
                .padding(.top, 8)
            Button("好", action: dismiss)
                .buttonStyle(ForestButtonStyle())
                .keyboardShortcut(.defaultAction)
                .padding(.top, 18)
        }
        .padding(.top, 25)
        .padding(.bottom, 20)
        .padding(.horizontal, 22)
        .frame(width: 310)
        .background(Color(.forestSurface))
    }

    static func present(message: String) {
        let panel = LoginFailurePanel(contentRect: .zero, styleMask: [.titled, .fullSizeContentView],
                                      backing: .buffered, defer: false)
        let hosting = NSHostingController(rootView: LoginFailureView(message: message) {
            NSApp.stopModal()
        })
        hosting.safeAreaRegions = []
        panel.title = "无法更新登录项"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.titlebarSeparatorStyle = .none
        panel.backgroundColor = NSColor(resource: .forestSurface)
        panel.contentViewController = hosting
        panel.setContentSize(hosting.view.fittingSize)
        panel.center()
        panel.isReleasedWhenClosed = false
        NSApp.runModal(for: panel)
        panel.close()
    }
}

private final class LoginFailurePanel: NSPanel {
    override func cancelOperation(_ sender: Any?) {
        NSApp.stopModal()
    }
}
