import SwiftUI

// MARK: - Brutal Math

struct MathProblem: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let answer: Int

    static func random() -> MathProblem {
        let a = Int.random(in: 11...19)
        let b = Int.random(in: 3...9)
        let c = Int.random(in: 12...49)
        switch Int.random(in: 0...2) {
        case 0:  return MathProblem(text: "(\(a) × \(b)) + \(c)", answer: a * b + c)
        case 1:  return MathProblem(text: "(\(a) + \(c)) × \(b)", answer: (a + c) * b)
        default: return MathProblem(text: "(\(a) × \(b)) − \(c)", answer: a * b - c)
        }
    }
}

struct MathMissionView: View {
    let mission: WakeMission
    let onComplete: () -> Void

    @State private var problems: [MathProblem] = []
    @State private var index = 0
    @State private var input = ""
    @State private var wrongShake = false

    var body: some View {
        VStack(spacing: 22) {
            MissionHeader(icon: "function",
                          title: "SOLVE OR SUFFER",
                          progress: Double(index) / Double(max(1, problems.count)),
                          detail: "PROBLEM \(min(index + 1, problems.count)) / \(problems.count)")

            VStack(spacing: 10) {
                Text(currentText)
                    .font(Theme.clock(40))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(Theme.textPrimary)
                Text(input.isEmpty ? "—" : input)
                    .font(Theme.clock(56))
                    .foregroundStyle(input.isEmpty ? Theme.textSecondary : Theme.hazard)
                    .offset(x: wrongShake ? 12 : 0)
                    .animation(.default, value: wrongShake)
            }
            .frame(maxWidth: .infinity)
            .panel()

            Keypad(
                onDigit: { input = String((input + $0).prefix(6)) },
                onDelete: { if !input.isEmpty { input.removeLast() } },
                onEnter: submit
            )
        }
        .onAppear {
            if problems.isEmpty {
                problems = (0..<max(1, mission.mathProblemCount)).map { _ in MathProblem.random() }
            }
        }
    }

    private var currentText: String {
        guard index < problems.count else { return "" }
        return problems[index].text + " = ?"
    }

    private func submit() {
        guard index < problems.count, let value = Int(input) else { return }
        if value == problems[index].answer {
            Haptics.notify(.success)
            input = ""
            if index + 1 >= problems.count {
                onComplete()
            } else {
                index += 1
            }
        } else {
            Haptics.notify(.error)
            input = ""
            withAnimation(.default) { wrongShake = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { wrongShake = false }
        }
    }
}

/// Numeric keypad with delete + enter.
private struct Keypad: View {
    let onDigit: (String) -> Void
    let onDelete: () -> Void
    let onEnter: () -> Void

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["⌫", "0", "✓"]]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { label in
                        keyButton(label)
                    }
                }
            }
        }
    }

    private func keyButton(_ label: String) -> some View {
        Button {
            Haptics.impact(.rigid, intensity: 0.8)
            switch label {
            case "⌫": onDelete()
            case "✓": onEnter()
            default:  onDigit(label)
            }
        } label: {
            Text(label)
                .font(Theme.clock(28))
                .foregroundStyle(label == "✓" ? Theme.background : Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 62)
                .background {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(label == "✓" ? Theme.hazard : Theme.surfaceHigh)
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shake

struct ShakeMissionView: View {
    let mission: WakeMission
    let onComplete: () -> Void

    @StateObject private var detector = ShakeDetector()

    var body: some View {
        VStack(spacing: 28) {
            MissionHeader(icon: "iphone.radiowaves.left.and.right",
                          title: "SHAKE IT OFF",
                          progress: detector.progress,
                          detail: "\(detector.count) / \(mission.shakeTarget) SHAKES")

            ProgressRing(progress: detector.progress,
                         center: "\(Int(detector.progress * 100))%",
                         caption: "SHAKE HARD")

            Text("Shake the phone as violently as you can until the meter hits 100%.")
                .font(Theme.display(14, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 30)
        }
        .onAppear {
            detector.target = mission.shakeTarget
            detector.onComplete = onComplete
            detector.start()
        }
        .onDisappear { detector.stop() }
    }
}

// MARK: - Steps

struct StepMissionView: View {
    let mission: WakeMission
    let onComplete: () -> Void

    @StateObject private var counter = StepCounter()

    var body: some View {
        VStack(spacing: 28) {
            MissionHeader(icon: "figure.walk.motion",
                          title: "WALK IT OUT",
                          progress: counter.progress,
                          detail: "\(counter.steps) / \(mission.stepTarget) STEPS")

            if StepCounter.isAvailable {
                ProgressRing(progress: counter.progress,
                             center: "\(counter.steps)",
                             caption: "KEEP WALKING")
                Text("Get up and take real steps away from your bed.")
                    .font(Theme.display(14, weight: .medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 30)
            } else {
                Text("Step counting isn't available on this device.")
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.caution)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
            }
        }
        .onAppear {
            counter.target = mission.stepTarget
            counter.onComplete = onComplete
            counter.start()
        }
        .onDisappear { counter.stop() }
    }
}

// MARK: - Barcode

struct BarcodeMissionView: View {
    let mission: WakeMission
    let onComplete: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            BarcodeScannerView(mode: .match(mission.barcodePayload)) { _ in
                onComplete()
            }
            ScannerReticle()
            VStack {
                Spacer()
                VStack(spacing: 6) {
                    Text("SCAN YOUR")
                        .font(Theme.mono(14, weight: .heavy))
                        .foregroundStyle(.white)
                    Text(mission.barcodeLabel.isEmpty ? "SAVED ITEM" : mission.barcodeLabel.uppercased())
                        .font(Theme.mono(26, weight: .black))
                        .foregroundStyle(Theme.hazard)
                    Text("No shortcuts. Only the exact saved barcode kills the siren.")
                        .font(Theme.display(12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                }
                .padding(.bottom, 50)
            }
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - Shared mission chrome

private struct MissionHeader: View {
    let icon: String
    let title: String
    let progress: Double
    let detail: String

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(Theme.hazard)
                Text(title)
                    .font(Theme.mono(20, weight: .black))
                    .tracking(1)
                    .foregroundStyle(Theme.textPrimary)
            }
            HazardProgressBar(value: progress)
            Text(detail)
                .font(Theme.mono(12, weight: .heavy))
                .tracking(1.5)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}

private struct ProgressRing: View {
    let progress: Double
    let center: String
    let caption: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.surfaceHigh, lineWidth: 18)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(Theme.hazard, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.2), value: progress)
            VStack(spacing: 4) {
                Text(center)
                    .font(Theme.clock(44))
                    .foregroundStyle(Theme.textPrimary)
                Text(caption)
                    .font(Theme.mono(11, weight: .heavy))
                    .tracking(1.5)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(width: 220, height: 220)
    }
}
