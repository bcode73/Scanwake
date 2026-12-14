import SwiftUI

struct EditAlarmView: View {

    @EnvironmentObject private var alarms: AlarmManager
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Alarm
    @State private var showPaywall = false
    @State private var paywallTrigger: String?
    @State private var capturingMissionID: UUID?

    init(alarm: Alarm) {
        _draft = State(initialValue: alarm)
    }

    /// Existing if the manager already tracks this id; otherwise it's a fresh alarm.
    private var isExisting: Bool { alarms.alarm(with: draft.id) != nil }

    private var canSave: Bool {
        draft.resolvedMissions.allSatisfy(\.isConfigured)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 20) {
                        timeSection
                        labelSection
                        repeatSection
                        toneSection
                        missionsSection
                        nightstandSection
                    }
                    .padding(16)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle(isExisting ? "EDIT ALARM" : "NEW ALARM")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(.body.weight(.heavy))
                        .foregroundStyle(canSave ? Theme.hazard : Theme.textSecondary)
                        .disabled(!canSave)
                }
            }
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView(trigger: paywallTrigger)
        }
        .sheet(item: capturingBinding) { _ in
            barcodeCaptureSheet
        }
    }

    // MARK: Time

    private var timeSection: some View {
        VStack(spacing: 4) {
            DatePicker("", selection: $draft.time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .colorScheme(.dark)
        }
        .frame(maxWidth: .infinity)
        .panel()
    }

    // MARK: Label

    private var labelSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("LABEL")
            TextField("WAKE UP", text: $draft.label)
                .font(Theme.mono(16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .textInputAutocapitalization(.characters)
                .submitLabel(.done)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    // MARK: Repeat

    private var repeatSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("REPEAT · \(draft.repeatDays.scheduleSummary)")
            HStack(spacing: 6) {
                ForEach(Weekday.ordered) { day in
                    let active = draft.repeatDays.contains(day)
                    Button {
                        Haptics.selection()
                        if active { draft.repeatDays.remove(day) } else { draft.repeatDays.insert(day) }
                    } label: {
                        Text(day.letter)
                            .font(Theme.mono(14, weight: .black))
                            .foregroundStyle(active ? Theme.background : Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(active ? Theme.hazard : Theme.surfaceHigh)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    // MARK: Tone

    private var toneSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("ALARM TONE")
            ForEach(AlarmTone.allCases) { tone in
                let selected = draft.tone == tone
                Button {
                    Haptics.selection()
                    draft.tone = tone
                    AlarmAudioEngine.shared.preview(tone: tone)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: tone.icon)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(selected ? Theme.hazard : Theme.textSecondary)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tone.title)
                                .font(Theme.mono(14, weight: .heavy))
                                .foregroundStyle(Theme.textPrimary)
                            Text(tone.subtitle)
                                .font(Theme.display(12, weight: .medium))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(selected ? Theme.hazard : Theme.textSecondary)
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
            Text("Tap a tone to preview the synthesised siren.")
                .font(Theme.display(11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .onDisappear { AlarmAudioEngine.shared.stop() }
    }

    // MARK: Missions

    private var missionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle("WAKE-UP MISSIONS")
                Spacer()
                addMissionMenu
            }

            if draft.missions.isEmpty {
                Text("At least one mission is required. Add Brutal Math (free) or unlock the rest.")
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }

            ForEach($draft.missions) { $mission in
                MissionEditorRow(
                    mission: $mission,
                    onScan: { capturingMissionID = mission.id },
                    onRemove: { draft.missions.removeAll { $0.id == mission.id } }
                )
            }

            Text("Chain multiple missions — the siren won't quit until every one is done.")
                .font(Theme.display(11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    private var addMissionMenu: some View {
        Menu {
            ForEach(MissionType.allCases) { type in
                Button {
                    addMission(type)
                } label: {
                    Label(type.title + (type.isPremium && !store.isUnlocked ? "  🔒" : ""), systemImage: type.icon)
                }
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(Theme.background)
                .padding(8)
                .background(Circle().fill(Theme.hazard))
        }
    }

    private func addMission(_ type: MissionType) {
        if type.isPremium && !store.isUnlocked {
            paywallTrigger = "\(type.title) needs the Lifetime Unlock"
            showPaywall = true
            return
        }
        Haptics.selection()
        let mission = WakeMission(type: type)
        draft.missions.append(mission)
        if type == .barcode {
            capturingMissionID = mission.id
        }
    }

    // MARK: Nightstand

    private var nightstandSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $draft.nightstandMode) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("BEDSIDE NIGHTSTAND MODE")
                        .font(Theme.mono(13, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Keep a dimmed clock on screen and fire full-volume audio on the exact second.")
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .tint(Theme.hazard)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    // MARK: Barcode capture

    private var capturingBinding: Binding<IdentifiableUUID?> {
        Binding(
            get: { capturingMissionID.map(IdentifiableUUID.init) },
            set: { capturingMissionID = $0?.id }
        )
    }

    private var barcodeCaptureSheet: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            BarcodeScannerView(mode: .capture) { code in
                if let id = capturingMissionID,
                   let idx = draft.missions.firstIndex(where: { $0.id == id }) {
                    draft.missions[idx].barcodePayload = code
                    if draft.missions[idx].barcodeLabel.isEmpty {
                        draft.missions[idx].barcodeLabel = "SAVED ITEM"
                    }
                }
                capturingMissionID = nil
            }
            ScannerReticle()
            VStack {
                Spacer()
                Text("SCAN THE ITEM YOU'LL KEEP BY THE SINK")
                    .font(Theme.mono(13, weight: .heavy))
                    .tracking(1)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                Text("Toothpaste · coffee jar · shampoo — anything away from bed.")
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.bottom, 6)
                Button("Cancel") { capturingMissionID = nil }
                    .buttonStyle(GhostButtonStyle())
                    .padding(.horizontal, 40)
                    .padding(.bottom, 30)
            }
        }
    }

    // MARK: Helpers

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(Theme.mono(12, weight: .heavy))
            .tracking(1.5)
            .foregroundStyle(Theme.hazard)
    }

    private func save() {
        guard canSave else { return }
        if draft.missions.isEmpty {
            draft.missions = [WakeMission(type: .math)]
        }
        Haptics.notify(.success)
        alarms.addOrUpdate(draft)
        dismiss()
    }
}

/// Lets a bare `UUID` drive a `.sheet(item:)`.
struct IdentifiableUUID: Identifiable { let id: UUID }

// MARK: - Mission editor row

private struct MissionEditorRow: View {
    @Binding var mission: WakeMission
    let onScan: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: mission.type.icon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.hazard)
                Text(mission.type.title)
                    .font(Theme.mono(14, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Button(action: onRemove) {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            config
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 12).fill(Theme.surfaceHigh)
        }
    }

    @ViewBuilder private var config: some View {
        switch mission.type {
        case .math:
            Stepper(value: $mission.mathProblemCount, in: 1...5) {
                Text("\(mission.mathProblemCount) equation\(mission.mathProblemCount == 1 ? "" : "s")")
                    .font(Theme.display(13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .tint(Theme.hazard)

        case .shake:
            Stepper(value: $mission.shakeTarget, in: 10...80, step: 5) {
                Text("\(mission.shakeTarget) shakes to 100%")
                    .font(Theme.display(13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .tint(Theme.hazard)

        case .steps:
            Stepper(value: $mission.stepTarget, in: 10...80, step: 5) {
                Text("\(mission.stepTarget) steps required")
                    .font(Theme.display(13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            .tint(Theme.hazard)

        case .barcode:
            VStack(alignment: .leading, spacing: 8) {
                TextField("ITEM NAME (e.g. COFFEE JAR)", text: $mission.barcodeLabel)
                    .font(Theme.mono(13, weight: .bold))
                    .textInputAutocapitalization(.characters)
                    .foregroundStyle(Theme.textPrimary)
                HStack {
                    if mission.barcodePayload.isEmpty {
                        Text("NO BARCODE SAVED YET")
                            .font(Theme.mono(11, weight: .heavy))
                            .foregroundStyle(Theme.caution)
                    } else {
                        Label("SAVED", systemImage: "checkmark.seal.fill")
                            .font(Theme.mono(11, weight: .heavy))
                            .foregroundStyle(Theme.success)
                    }
                    Spacer()
                    Button(mission.barcodePayload.isEmpty ? "SCAN ITEM" : "RESCAN", action: onScan)
                        .font(Theme.mono(12, weight: .heavy))
                        .foregroundStyle(Theme.hazard)
                }
            }
        }
    }
}
