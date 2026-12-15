import SwiftUI

/// Victory screen shown after every mission is cleared. Renders a 9:16 card with
/// `ImageRenderer` and shares it via `ShareLink` for IG Stories / group chats.
struct WakeReceiptView: View {

    let alarm: Alarm
    let secondsToWake: TimeInterval
    let onDone: () -> Void

    @State private var shareImage: Image?

    private var card: ReceiptCard {
        ReceiptCard(alarm: alarm, secondsToWake: secondsToWake)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 20) {
                Text("YOU'RE UP.")
                    .font(Theme.mono(28, weight: .black))
                    .tracking(2)
                    .foregroundStyle(Theme.success)
                    .padding(.top, 20)

                card
                    .frame(maxWidth: 320)
                    .aspectRatio(9.0 / 16.0, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: Theme.hazard.opacity(0.4), radius: 24)

                VStack(spacing: 10) {
                    if let shareImage {
                        ShareLink(
                            item: shareImage,
                            preview: SharePreview("My RoastAlarm receipt", image: shareImage)
                        ) {
                            Label("Share Receipt", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(HazardButtonStyle())
                    } else {
                        Text("Preparing card…")
                            .font(Theme.mono(13, weight: .bold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                    }

                    Button("Done", action: onDone)
                        .buttonStyle(GhostButtonStyle())
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .task { await render() }
    }

    @MainActor
    private func render() async {
        let renderer = ImageRenderer(content: card.frame(width: 1080, height: 1920))
        renderer.scale = 1
        if let uiImage = renderer.uiImage {
            shareImage = Image(uiImage: uiImage)
        }
    }
}

/// The pure, render-safe 9:16 card content.
struct ReceiptCard: View {
    let alarm: Alarm
    let secondsToWake: TimeInterval

    private var durationText: String {
        let total = Int(secondsToWake.rounded())
        if total < 60 { return "\(total)s" }
        return "\(total / 60)m \(total % 60)s"
    }

    private var missionText: String {
        alarm.resolvedMissions.map(\.type.title).joined(separator: " + ")
    }

    private var dateText: String {
        let f = DateFormatter()
        f.dateFormat = "EEE d MMM"
        return f.string(from: Date()).uppercased()
    }

    var body: some View {
        GeometryReader { geo in
            let unit = geo.size.height / 100   // scale everything to the card height

            ZStack {
                Theme.background
                VStack(alignment: .leading, spacing: unit * 2.5) {
                    HStack(spacing: unit * 1.2) {
                        RoundedRectangle(cornerRadius: unit)
                            .fill(Theme.hazard)
                            .frame(width: unit * 5, height: unit * 5)
                            .overlay {
                                Image(systemName: "alarm.fill")
                                    .font(.system(size: unit * 2.6, weight: .black))
                                    .foregroundStyle(Theme.background)
                            }
                        Text("ROASTALARM")
                            .font(.system(size: unit * 3.2, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(dateText)
                            .font(.system(size: unit * 1.8, weight: .heavy, design: .monospaced))
                            .foregroundStyle(Theme.textSecondary)
                    }

                    Spacer()

                    Text("SIREN SURVIVED")
                        .font(.system(size: unit * 2.4, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Theme.hazard)
                    Text(durationText)
                        .font(.system(size: unit * 18, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)

                    stat("WOKE AT", "\(alarm.timeText) \(alarm.meridiem)", unit: unit)
                    stat("MISSION", missionText.uppercased(), unit: unit)

                    Spacer()

                    Text("BEAT YOUR ALARM. NO SNOOZE. NO MERCY.")
                        .font(.system(size: unit * 1.9, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(unit * 5)
            }
        }
    }

    private func stat(_ key: String, _ value: String, unit: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: unit * 0.4) {
            Text(key)
                .font(.system(size: unit * 1.8, weight: .heavy, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
            Text(value)
                .font(.system(size: unit * 3.4, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        }
    }
}
