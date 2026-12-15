import SwiftUI

struct AlarmListView: View {

    @EnvironmentObject private var alarms: AlarmManager
    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var app: AppState

    @State private var editing: Alarm?
    @State private var showPaywall = false
    @State private var paywallTrigger: String?
    @State private var showVoices = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if alarms.alarms.isEmpty {
                    emptyState
                } else {
                    list
                }

                VStack { Spacer(); addBar }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { BrandMark() }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 18) {
                        Button {
                            Haptics.selection()
                            showVoices = true
                        } label: {
                            Image(systemName: "waveform.badge.mic")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Theme.hazard)
                        }
                        Button {
                            Haptics.selection()
                            app.showNightstand = true
                        } label: {
                            Image(systemName: "bed.double.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Theme.hazard)
                        }
                    }
                }
            }
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .sheet(item: $editing) { alarm in
            EditAlarmView(alarm: alarm)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView(trigger: paywallTrigger)
        }
        .sheet(isPresented: $showVoices) {
            VoiceLibraryView()
        }
        .fullScreenCover(isPresented: $app.showNightstand) {
            NightstandView()
        }
    }

    // MARK: List

    private var list: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(alarms.alarms) { alarm in
                    AlarmRow(
                        alarm: alarm,
                        onToggle: { alarms.toggle(alarm) },
                        onTap: { editing = alarm },
                        onDelete: { alarms.delete(alarm) }
                    )
                }
                if !store.isUnlocked {
                    freeTierBanner
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 130)
        }
    }

    private var freeTierBanner: some View {
        Button {
            paywallTrigger = "You're on the Free tier"
            showPaywall = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill").foregroundStyle(Theme.hazard)
                VStack(alignment: .leading, spacing: 2) {
                    Text("FREE TIER — 1 ALARM + MATH")
                        .font(Theme.mono(12, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Unlock barcode, shake, steps & unlimited alarms — \(store.priceText)")
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
            }
            .panel()
        }
        .buttonStyle(.plain)
    }

    // MARK: Empty

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "alarm.fill")
                .font(.system(size: 60, weight: .black))
                .foregroundStyle(Theme.hazard)
            Text("NO ALARMS ARMED")
                .font(Theme.mono(22, weight: .black))
                .tracking(1.5)
                .foregroundStyle(Theme.textPrimary)
            Text("Set a brutal wake-up that refuses to quit until you're physically out of bed.")
                .font(Theme.display(15, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 40)
        }
        .padding(.bottom, 80)
    }

    // MARK: Add

    private var addBar: some View {
        Button {
            attemptAdd()
        } label: {
            HStack {
                Image(systemName: "plus.circle.fill")
                Text("New Alarm")
            }
        }
        .buttonStyle(HazardButtonStyle())
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .background {
            LinearGradient(colors: [Theme.background.opacity(0), Theme.background],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
    }

    private func attemptAdd() {
        Haptics.selection()
        guard alarms.canAddAlarm(isUnlocked: store.isUnlocked) else {
            paywallTrigger = "A 2nd alarm needs the Lifetime Unlock"
            showPaywall = true
            return
        }
        editing = Alarm()
    }
}

// MARK: - Row

private struct AlarmRow: View {
    let alarm: Alarm
    let onToggle: () -> Void
    let onTap: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(alarm.timeText)
                        .font(Theme.clock(52))
                        .foregroundStyle(alarm.isEnabled ? Theme.textPrimary : Theme.textSecondary)
                    Text(alarm.meridiem)
                        .font(Theme.mono(18, weight: .black))
                        .foregroundStyle(alarm.isEnabled ? Theme.hazard : Theme.textSecondary)
                    Spacer()
                    Toggle("", isOn: Binding(get: { alarm.isEnabled }, set: { _ in onToggle() }))
                        .labelsHidden()
                        .tint(Theme.hazard)
                }

                HStack(spacing: 8) {
                    Text(alarm.label.isEmpty ? "WAKE UP" : alarm.label.uppercased())
                        .font(Theme.mono(13, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text("·").foregroundStyle(Theme.textSecondary)
                    Text(alarm.scheduleText)
                        .font(Theme.mono(12, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                }

                FlowChips(items: alarm.resolvedMissions.map { "\($0.type.title): \($0.summary)" })
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(alarm.isEnabled ? 1 : 0.55)
            .panel()
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Delete Alarm", systemImage: "trash")
            }
        }
    }
}

/// Simple wrapping chip row.
private struct FlowChips: View {
    let items: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                Chip(text: item, active: true)
            }
        }
    }
}
