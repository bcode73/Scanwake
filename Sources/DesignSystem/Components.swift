import SwiftUI

// MARK: - Buttons

/// The primary hazard-orange call to action.
struct HazardButtonStyle: ButtonStyle {
    var filled: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.mono(17, weight: .heavy))
            .tracking(1.5)
            .textCase(.uppercase)
            .foregroundStyle(filled ? Theme.background : Theme.hazard)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background {
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(filled ? Theme.hazard : Color.clear)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                            .stroke(Theme.hazard, lineWidth: filled ? 0 : 2)
                    }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A neutral dark button for secondary actions.
struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.mono(15, weight: .bold))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(Theme.surfaceHigh)
            }
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - Containers

struct PanelBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(Theme.surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    }
            }
    }
}

extension View {
    func panel() -> some View { modifier(PanelBackground()) }
}

// MARK: - Branding

struct BrandMark: View {
    var compact: Bool = false
    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.hazard)
                    .frame(width: compact ? 26 : 34, height: compact ? 26 : 34)
                Image(systemName: "alarm.fill")
                    .font(.system(size: compact ? 14 : 18, weight: .black))
                    .foregroundStyle(Theme.background)
            }
            if !compact {
                VStack(alignment: .leading, spacing: 0) {
                    Text("ROASTALARM")
                        .font(Theme.mono(20, weight: .black))
                        .tracking(2)
                        .foregroundStyle(Theme.textPrimary)
                    Text("NO-MERCY ALARM")
                        .font(Theme.mono(9, weight: .heavy))
                        .tracking(3)
                        .foregroundStyle(Theme.hazard)
                }
            }
        }
    }
}

/// Small uppercase chip (used for repeat days + mission tags).
struct Chip: View {
    let text: String
    var active: Bool = false
    var body: some View {
        Text(text)
            .font(Theme.mono(11, weight: .heavy))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(active ? Theme.background : Theme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background {
                Capsule().fill(active ? Theme.hazard : Theme.surfaceHigh)
            }
    }
}

/// Thick industrial progress bar.
struct HazardProgressBar: View {
    var value: Double           // 0...1
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.surfaceHigh)
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.hazard)
                    .frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: 14)
        .animation(.easeOut(duration: 0.25), value: value)
    }
}
