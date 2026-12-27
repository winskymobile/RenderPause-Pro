import SwiftUI

struct PreferencesView: View {
    @ObservedObject var model: UIAppModel

    var body: some View {
        VStack(spacing: 0) {
            header
            HStack(spacing: 0) {
                roster
                sidebar
            }
        }
        .foregroundStyle(Color(.forestText))
        .background(Color(.forestSurface))
        .tint(Color(.forestAccent))
        .ignoresSafeArea(.container, edges: .top)
        .onAppear { model.refresh() }
    }

    private var header: some View {
        let monitoring = model.settings.monitoringEnabled
        let seconds = Int(model.settings.backgroundSeconds)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text(BundleIdentity.appName)
                    .font(.system(size: 13, weight: .semibold))
                Text(AppVersion.localMarketing().displayWithV)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(.forestSecondary))
            }
            .padding(.leading, 93)
            .frame(height: 45)
            HStack(spacing: 14) {
                Text(monitoring ? "监控中" : "已暂停")
                    .font(.system(size: 23, weight: .semibold))
                    .tracking(-0.4)
                Toggle("启用监控", isOn: Binding(
                    get: { model.settings.monitoringEnabled },
                    set: model.setMonitoring
                ))
                .toggleStyle(ForestToggleStyle(kind: .monitor))
                .offset(y: 1)
            }
            .frame(height: 31)
            .padding(.top, 9)
            .padding(.leading, 26)
            Text(monitoring
                 ? "窗口完全被遮挡 \(seconds) 秒后自动隐藏，切回即恢复。"
                 : "暂停期间不自动隐藏，名单勾选保持不变。")
                .font(.system(size: 12.5))
                .opacity(0.85)
                .frame(height: 18)
                .padding(.top, 7)
                .padding(.leading, 26)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 132, alignment: .top)
        .background(ForestScene(placement: .preferences, monitoring: monitoring))
    }

    private var roster: some View {
        VStack(spacing: 0) {
            HStack {
                Text("应用名单")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                addButton
            }
            .padding(.leading, 9)
            .padding(.trailing, 7)
            .frame(height: 59)

            if model.rules.isEmpty {
                emptyRoster
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.rules) { rule in
                            RuleRowView(model: model, rule: rule)
                                .overlay(alignment: .top) {
                                    if rule.id != model.rules.first?.id {
                                        Color(.forestLine)
                                            .frame(height: 0.7)
                                            .padding(.leading, 78)
                                            .padding(.trailing, 9)
                                    }
                                }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.horizontal, 17)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var addButton: some View {
        Button(action: model.addRunningApps) {
            HStack(spacing: 5) {
                Image(.forestPlus)
                Text("添加")
            }
        }
        .buttonStyle(ForestButtonStyle(height: 28))
        .frame(width: 70)
        .accessibilityLabel("添加应用")
    }

    private var emptyRoster: some View {
        VStack(spacing: 0) {
            Image(.forestStack)
                .overlay(alignment: .bottomTrailing) {
                    Image(.forestAddCircle)
                        .background(Color(.forestBadge), in: Circle())
                        .offset(x: 6, y: 6)
                }
                .foregroundStyle(Color(.forestAction))
                .frame(width: 56, height: 56)
                .background(Color(.forestBadge), in: RoundedRectangle(cornerRadius: 17))
                .accessibilityHidden(true)
            Text("还没有应用")
                .font(.system(size: 15, weight: .semibold))
                .padding(.top, 12)
            Text("添加需要在后台自动隐藏的应用。")
                .font(.system(size: 12.5))
                .foregroundStyle(Color(.forestSecondary))
                .padding(.top, 6)
            addButton.padding(.top, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 19) {
            GeneralSettings(model: model)
            RecentActivity(entries: model.logEntries, count: model.todayOptimizeCount)
        }
        .padding(.top, 18)
        .padding(.leading, 23)
        .padding(.trailing, 22)
        .padding(.bottom, 14)
        .frame(width: 284)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(.forestPane))
        .overlay(alignment: .leading) {
            Color(.forestLine).frame(width: 0.7)
        }
    }
}

private struct RuleRowView: View {
    @ObservedObject var model: UIAppModel
    let rule: AppRule
    @State private var hovering = false
    @State private var hoveringRemove = false

    var body: some View {
        HStack(spacing: 8) {
            Toggle("监控 \(rule.displayName)", isOn: Binding(
                get: { rule.enabled },
                set: { model.setRuleEnabled(bundleID: rule.bundleID, enabled: $0) }
            ))
            .toggleStyle(ForestToggleStyle(kind: .rule))
            Image(nsImage: UIAppModel.appIcon(for: rule.bundleID))
                .resizable()
                .interpolation(.high)
                .frame(width: 33, height: 33)
                .opacity(rule.enabled ? 1 : 0.65)
                .accessibilityHidden(true)
            Text(rule.displayName)
                .font(.system(size: 13.5, weight: rule.enabled ? .medium : .regular))
                .foregroundStyle(Color(rule.enabled ? .forestText : .forestSecondary))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(rule.displayName)
            statusLabel
            Button {
                model.removeRule(bundleID: rule.bundleID)
            } label: {
                Image(.forestTrash)
                    .foregroundStyle(Color(hoveringRemove ? .forestDanger : .forestSecondary))
                    .padding(.leading, 5)
                    .frame(width: 31, height: 27)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hoveringRemove = $0 }
            .help("移除 \(rule.displayName)")
            .accessibilityLabel("移除 \(rule.displayName)")
        }
        .padding(.leading, 2)
        .padding(.trailing, 3)
        .frame(height: 49)
        .background(hovering ? Color(.forestHover) : .clear, in: RoundedRectangle(cornerRadius: 10))
        .onHover { hovering = $0 }
    }

    private var statusLabel: some View {
        let status = model.status(for: rule)
        return HStack(spacing: 5) {
            switch status {
            case .monitoring:
                Circle().fill(Color(.forestAccent)).frame(width: 7, height: 7).frame(width: 15)
            case .notRunning:
                Circle().strokeBorder(lineWidth: 1.25).frame(width: 7, height: 7).frame(width: 15)
            case .hidden:
                Image(.forestHidden)
            case .disabled:
                Image(.forestDisabled)
            }
            Text(status.rawValue)
                .font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(Color(status == .monitoring ? .forestAction : .forestSecondary))
        .opacity(status.labelOpacity)
        .frame(width: 64)
        .accessibilityElement(children: .combine)
    }
}
