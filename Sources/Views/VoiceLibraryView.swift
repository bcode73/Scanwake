import SwiftUI

/// Browse the voice library: bundled + OTA clips, their offline status, preview and manual
/// re-download / "check for new voices".
struct VoiceLibraryView: View {

    @EnvironmentObject private var voices: VoiceLibrary
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var showPaywall = false
    @State private var showRecorder = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 14) {
                        header
                        if !store.isUnlocked { unlockBanner }
                        recordButton
                        if voices.entries.isEmpty {
                            emptyState
                        } else {
                            ForEach(voices.entries) { entry in row(entry) }
                        }
                        footer
                    }
                    .padding(16)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("VOICE PACKS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }.foregroundStyle(Theme.hazard)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await voices.refreshFromOTA() }
                    } label: {
                        if voices.isRefreshing {
                            ProgressView().tint(Theme.hazard)
                        } else {
                            Image(systemName: "arrow.clockwise").foregroundStyle(Theme.hazard)
                        }
                    }
                    .disabled(voices.isRefreshing)
                }
            }
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .onDisappear { AlarmAudioEngine.shared.stop() }
        .sheet(isPresented: $showPaywall) {
            PaywallView(trigger: "Custom voices need the Lifetime Unlock")
        }
        .sheet(isPresented: $showRecorder) {
            RecordVoiceView()
        }
    }

    private var recordButton: some View {
        Button {
            Haptics.selection()
            if store.isUnlocked { showRecorder = true } else { showPaywall = true }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "mic.circle.fill").font(.system(size: 20, weight: .bold))
                Text("Record your own voice")
                Spacer(minLength: 0)
                Image(systemName: store.isUnlocked ? "chevron.right" : "lock.fill")
                    .font(.system(size: 13, weight: .bold))
            }
            .font(Theme.mono(14, weight: .heavy))
            .foregroundStyle(Theme.background)
            .padding(.vertical, 15)
            .padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(Theme.hazard))
        }
        .buttonStyle(.plain)
    }

    private var unlockBanner: some View {
        Button {
            Haptics.selection()
            showPaywall = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill").foregroundStyle(Theme.hazard)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PREVIEW FREE · UNLOCK TO USE")
                        .font(Theme.mono(12, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Setting a voice as your alarm is part of the \(store.priceText) Lifetime Unlock.")
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel()
        }
        .buttonStyle(.plain)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CUSTOM WAKE-UP VOICES")
                .font(Theme.mono(15, weight: .black)).tracking(1)
                .foregroundStyle(Theme.textPrimary)
            Text("Bundled voices work the instant you install. New voices download automatically over the air the next time you open the app, then stay available offline.")
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    @ViewBuilder
    private func row(_ e: VoiceLibrary.Entry) -> some View {
        let body = HStack(spacing: 12) {
            Image(systemName: e.clip.userRecorded ? "mic.fill" : "waveform.badge.mic")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.hazard)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(e.clip.title)
                    .font(Theme.mono(14, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                Text(e.clip.subtitle)
                    .font(Theme.display(12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
                statusLine(e)
            }
            Spacer(minLength: 0)
            trailing(e)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()

        if e.clip.userRecorded {
            body.contextMenu {
                Button(role: .destructive) {
                    voices.deleteUserRecording(id: e.id)
                } label: {
                    Label("Delete recording", systemImage: "trash")
                }
            }
        } else {
            body
        }
    }

    @ViewBuilder
    private func statusLine(_ e: VoiceLibrary.Entry) -> some View {
        if e.clip.userRecorded {
            badge("● YOUR RECORDING · OFFLINE · HOLD TO DELETE", Theme.success)
        } else if e.clip.bundled {
            badge("BUNDLED · OFFLINE", Theme.success)
        } else if e.downloading {
            badge("DOWNLOADING…", Theme.caution)
        } else if e.downloaded {
            badge("DOWNLOADED · OFFLINE", Theme.success)
        } else if e.failed {
            badge("DOWNLOAD FAILED — TAP CLOUD", Theme.hazard)
        } else {
            badge("☁ NOT DOWNLOADED", Theme.textSecondary)
        }
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(Theme.mono(10, weight: .heavy)).tracking(0.5)
            .foregroundStyle(color)
    }

    @ViewBuilder
    private func trailing(_ e: VoiceLibrary.Entry) -> some View {
        if e.downloading {
            ProgressView().tint(Theme.hazard)
        } else if e.availableOffline {
            Button {
                if let url = voices.resolvedURL(forClipID: e.id) {
                    AlarmAudioEngine.shared.previewVoice(url: url)
                }
            } label: {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.hazard)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                Task { await voices.download(clipID: e.id) }
            } label: {
                Image(systemName: "icloud.and.arrow.down.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Theme.textSecondary)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform.slash")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Theme.textSecondary)
            Text("No voices yet")
                .font(Theme.mono(15, weight: .heavy))
                .foregroundStyle(Theme.textPrimary)
            Text("Tap refresh to check for voice packs over the air.")
                .font(Theme.display(13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let error = voices.lastError {
                Text(error)
                    .font(Theme.display(12, weight: .semibold))
                    .foregroundStyle(Theme.caution)
                    .multilineTextAlignment(.center)
            }
            if let last = voices.lastRefresh {
                Text("Last checked \(last.formatted(date: .abbreviated, time: .shortened))")
                    .font(Theme.mono(10, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.top, 4)
    }
}
