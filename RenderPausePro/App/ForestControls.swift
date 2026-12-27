import SwiftUI

/// The same 740 × 132 vector scene has a different crop on each surface.
/// Keep it anchored to the right when the preferences window grows.
struct ForestScene: View {
    enum Placement {
        case preferences, menu, welcome
    }

    let placement: Placement
    var monitoring = true

    var body: some View {
        Color(.forestGlade)
            .overlay(alignment: .topTrailing) {
                switch placement {
                case .preferences:
                    artwork(width: 740)
                        .overlay {
                            mist(start: 0.21, middle: 0.406, end: 0.627)
                        }
                case .menu:
                    let scale = 70.0 / 132
                    let clear = monitoring ? 125.0 : 163.0
                    artwork(width: 740 * scale)
                        .offset(x: 38 * scale)
                        .overlay(alignment: .trailing) {
                            mist(start: (clear - 18) / 288, middle: clear / 288, end: (clear + 61) / 288)
                                .frame(width: 288)
                        }
                        .frame(width: 288, alignment: .trailing)
                        .clipped()
                case .welcome:
                    artwork(width: 740 * 440 / 525)
                        .offset(y: -4)
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func artwork(width: CGFloat) -> some View {
        Image(monitoring ? .forestActive : .forestPaused)
            .resizable()
            .frame(width: width, height: width * 132 / 740)
    }

    private func mist(start: CGFloat, middle: CGFloat, end: CGFloat) -> some View {
        let color = Color(.forestGlade)
        return LinearGradient(stops: [
            .init(color: color, location: start),
            .init(color: color.opacity(0.9), location: middle),
            .init(color: color.opacity(0), location: end)
        ], startPoint: .leading, endPoint: .trailing)
    }
}

struct ForestButtonStyle: ButtonStyle {
    var primary = true
    var height: CGFloat = 30
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: height > 30 ? 14 : 13, weight: .semibold))
            .foregroundStyle(Color(primary ? .forestOnAccent : .forestText))
            .frame(maxWidth: .infinity, minHeight: height)
            .background {
                Capsule()
                    .fill(Color(primary ? .forestAccent : .forestCard))
                    .overlay {
                        if !primary {
                            Capsule().strokeBorder(Color(.forestStroke), lineWidth: 0.75)
                        }
                    }
                    .shadow(color: .black.opacity(0.09), radius: 1, y: 1)
            }
            .contentShape(Capsule())
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
    }
}

struct ForestLinkStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Color(.forestAction))
            .frame(minHeight: 25)
            .contentShape(Rectangle())
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.7 : 1)
    }
}

struct ForestToggleStyle: ToggleStyle {
    enum Kind { case monitor, login, rule }
    let kind: Kind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        return Button {
            configuration.isOn.toggle()
        } label: {
            if kind == .rule {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(on ? Color(.forestAccent) : Color.clear)
                    .overlay {
                        if on {
                            Image(.forestCheck).foregroundStyle(Color(.forestOnAccent))
                        } else {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color(.forestInactive), lineWidth: 1.4)
                        }
                    }
                    .frame(width: 16, height: 16)
                    .frame(width: 26, height: 30)
                    .contentShape(Rectangle())
            } else {
                Capsule()
                    .fill(Color(on ? .forestAccent : .forestInactive))
                    .frame(width: kind == .monitor ? 35 : 33, height: kind == .monitor ? 21 : 20)
                    .overlay(alignment: on ? .trailing : .leading) {
                        Circle()
                            .fill(on ? Color(.forestOnAccent) : .white)
                            .padding(2)
                            .shadow(color: .black.opacity(0.1), radius: 1, y: 1)
                            .aspectRatio(1, contentMode: .fit)
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.14), value: on)
                    .frame(height: 30)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.automatic)
        }
    }
}
