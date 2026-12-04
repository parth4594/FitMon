import SwiftUI

/// Bottom rest-timer bar: progress fill, −15s / +15s, Skip.
struct RestTimerBar: View {
    @EnvironmentObject private var restTimer: RestTimer
    @EnvironmentObject private var heartRate: HeartRateMonitor

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Rest").font(.subheadline).foregroundStyle(Theme.textSecondary)
                Spacer()
                if let bpm = heartRate.currentBPM {
                    Label("\(Int(bpm)) bpm", systemImage: "heart.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.heart)
                }
            }
            HStack(spacing: 12) {
                Button("−15") { restTimer.adjust(by: -15) }.buttonStyle(.bordered).tint(Theme.textSecondary)
                Text(restTimer.remaining.clockString)
                    .font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                    .frame(maxWidth: .infinity)
                Button("+15") { restTimer.adjust(by: 15) }.buttonStyle(.bordered).tint(Theme.textSecondary)
                Button("Skip") { restTimer.skip() }.buttonStyle(.borderedProminent).foregroundStyle(.black)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.elevated)
                    Capsule().fill(Theme.accent).frame(width: geo.size.width * restTimer.progress)
                        .animation(.linear(duration: 0.25), value: restTimer.progress)
                }
            }
            .frame(height: 6)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.separator))
    }
}
