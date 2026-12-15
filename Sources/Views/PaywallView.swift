import SwiftUI

/// Hard paywall. Shown when the user reaches for a premium mission or a 2nd alarm.
struct PaywallView: View {

    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    /// Optional context line, e.g. "Barcode Scan is a Lifetime feature".
    var trigger: String?

    private let features: [(icon: String, title: String, detail: String)] = [
        ("barcode.viewfinder", "Barcode / QR Scan", "The hero mission — scan a real household item to shut it off."),
        ("waveform.badge.mic", "Custom Voices", "Wake to brutal recorded voices, with fresh ones added over the air."),
        ("iphone.radiowaves.left.and.right", "Shake-to-Wake", "40 vigorous shakes before the siren dies."),
        ("figure.walk.motion", "Walk Steps", "Force yourself to physically leave the bed."),
        ("alarm.fill", "Unlimited Alarms", "Stack as many brutal alarms as you need."),
        ("bolt.slash.fill", "No Subscriptions", "Pay once. Yours forever. No accounts, no cloud.")
    ]

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    header
                    featureList
                    Spacer(minLength: 8)
                }
                .padding(20)
                .padding(.bottom, 180)
            }

            VStack { Spacer(); purchaseBar }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                Haptics.selection()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(12)
                    .background(Circle().fill(Theme.surfaceHigh))
            }
            .padding(16)
        }
        .onChange(of: store.isUnlocked) { _, unlocked in
            if unlocked { dismiss() }
        }
    }

    private var header: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.hazard)
                    .frame(width: 76, height: 76)
                Image(systemName: "lock.open.fill")
                    .font(.system(size: 34, weight: .black))
                    .foregroundStyle(Theme.background)
            }
            .padding(.top, 36)

            Text("UNLOCK ROASTALARM")
                .font(Theme.mono(26, weight: .black))
                .tracking(1.5)
                .foregroundStyle(Theme.textPrimary)

            if let trigger {
                Text(trigger.uppercased())
                    .font(Theme.mono(12, weight: .heavy))
                    .tracking(1)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.hazard)
            }

            Text("Every other barcode alarm charges $7.99–$14.99 every month. RoastAlarm is one price, forever.")
                .font(Theme.display(15, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 8)
        }
    }

    private var featureList: some View {
        VStack(spacing: 12) {
            ForEach(features, id: \.title) { f in
                HStack(spacing: 14) {
                    Image(systemName: f.icon)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Theme.hazard)
                        .frame(width: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(f.title)
                            .font(Theme.mono(14, weight: .heavy))
                            .foregroundStyle(Theme.textPrimary)
                        Text(f.detail)
                            .font(Theme.display(13, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel()
            }
        }
    }

    private var purchaseBar: some View {
        VStack(spacing: 10) {
            Button {
                Task { await store.purchase() }
            } label: {
                if store.purchaseInFlight {
                    ProgressView().tint(Theme.background)
                } else {
                    Text("Unlock Everything — \(store.priceText) Forever")
                }
            }
            .buttonStyle(HazardButtonStyle())
            .disabled(store.purchaseInFlight)

            Button {
                Task { await store.restore() }
            } label: {
                Text("Restore Purchases")
            }
            .buttonStyle(GhostButtonStyle())
            .disabled(store.purchaseInFlight)

            Text("One-time payment · No subscription · No account")
                .font(Theme.mono(10, weight: .bold))
                .tracking(1)
                .foregroundStyle(Theme.textSecondary)

            if let error = store.lastError {
                Text(error)
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(Theme.caution)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(20)
        .background {
            Rectangle()
                .fill(Theme.background)
                .overlay(alignment: .top) { Rectangle().fill(Theme.stroke).frame(height: 1) }
                .ignoresSafeArea()
        }
    }
}
