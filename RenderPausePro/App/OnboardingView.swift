import SwiftUI

struct OnboardingView: View {
    @ObservedObject var model: UIAppModel

    var body: some View {
        VStack(spacing: 0) {
            ForestScene(placement: .welcome)
                .frame(height: 106)
            VStack(spacing: 0) {
                Text("欢迎使用 RenderPause Pro")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(height: 29)
                Text("自动隐藏闲置窗口，减少后台渲染。")
                    .foregroundStyle(Color(.forestSecondary))
                    .frame(height: 19)
                    .padding(.top, 5)

                VStack(alignment: .leading, spacing: 9) {
                    step(.forestAddCircle, "只管理你主动加入名单的应用。")
                    step(.forestTimer, "窗口完全被遮挡 \(Int(model.settings.backgroundSeconds)) 秒后自动隐藏。")
                    step(.forestRestore, "切回应用，窗口立即恢复。")
                }
                .padding(.top, 18)
                .padding(.bottom, 19)

                Button("开始使用", action: model.finishOnboarding)
                    .buttonStyle(ForestButtonStyle(height: 34))
                    .keyboardShortcut(.defaultAction)

                HStack(spacing: 29) {
                    Button("添加应用…", action: model.addRunningApps)
                    Button("辅助功能设置…", action: model.openAccessibilitySettings)
                }
                .buttonStyle(ForestLinkStyle())
                .padding(.top, 11)
            }
            .padding(.horizontal, 36)
            .padding(.top, 15)
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .foregroundStyle(Color(.forestText))
        .frame(width: 440, height: 380)
        .background(Color(.forestSurface))
        .ignoresSafeArea(.container, edges: .top)
    }

    private func step(_ icon: ImageResource, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(icon).resizable().frame(width: 17, height: 17)
                .foregroundStyle(Color(.forestAction))
                .accessibilityHidden(true)
            Text(text)
        }
        .frame(height: 19)
    }
}
