import Charts
import SwiftUI

/// Save sheet: name the workout, review stats and heart-rate curve, then save locally +
/// push to Supabase.
struct FinishWorkoutView: View {
    @EnvironmentObject private var store: WorkoutStore
    @EnvironmentObject private var catalog: ExerciseCatalog
    @EnvironmentObject private var heartRate: HeartRateMonitor
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var notes = ""
    @State private var saving = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TextField("Workout title", text: $title)
                        .font(.title2.weight(.bold))
                    if let workout = store.active {
                        HStack {
                            StatBlock(label: "Duration", value: workout.duration.shortDuration)
                            StatBlock(label: "Volume", value: "\(Int(workout.volume)) kg")
                            StatBlock(label: "Sets", value: "\(workout.completedSets.count)")
                        }
                        .padding(14).fitmonCard()
                        HeartRateChart(samples: heartRate.samples)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Notes").font(.subheadline).foregroundStyle(Theme.textSecondary)
                        TextField("How did it go?", text: $notes, axis: .vertical)
                            .lineLimit(3...6)
                            .padding(12).fitmonCard()
                    }
                    Label(
                        store.service.isConfigured ? "Saves to your Supabase (raw.workout_sessions, raw.sets, raw.workout_heart_rate)"
                            : "Supabase not configured — saved on this device and synced later",
                        systemImage: store.service.isConfigured ? "icloud.and.arrow.up" : "externaldrive"
                    )
                    .font(.footnote).foregroundStyle(Theme.textSecondary)
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("Save Workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Back") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        saving = true
                        Task {
                            if let active = store.active { catalog.remember(active) }
                            await store.finishWorkout(title: title, notes: notes)
                            saving = false
                            dismiss()
                        }
                    } label: {
                        if saving { ProgressView() } else { Text("Save").fontWeight(.semibold) }
                    }
                    .buttonStyle(.borderedProminent).foregroundStyle(.black)
                    .disabled(saving || title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .onAppear { title = store.active?.title ?? "" }
    }
}

struct HeartRateChart: View {
    let samples: [HeartRateSample]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Heart Rate", systemImage: "heart.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.heart)
                Spacer()
                if let avg = average, let max = samples.map(\.bpm).max() {
                    Text("avg \(Int(avg)) · max \(Int(max)) bpm").font(.caption).foregroundStyle(Theme.textSecondary)
                }
            }
            if samples.count < 2 {
                Text("No heart-rate samples yet. Wear your Apple Watch and start a strength workout on it for live readings.")
                    .font(.footnote).foregroundStyle(Theme.textSecondary)
            } else {
                Chart(samples) { sample in
                    AreaMark(x: .value("Time", sample.date), y: .value("BPM", sample.bpm))
                        .foregroundStyle(.linearGradient(colors: [Theme.heart.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.catmullRom)
                    LineMark(x: .value("Time", sample.date), y: .value("BPM", sample.bpm))
                        .foregroundStyle(Theme.heart)
                        .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: (samples.map(\.bpm).min() ?? 60) - 10 ... (samples.map(\.bpm).max() ?? 180) + 10)
                .frame(height: 140)
            }
        }
        .padding(14).fitmonCard()
    }

    private var average: Double? {
        samples.isEmpty ? nil : samples.map(\.bpm).reduce(0, +) / Double(samples.count)
    }
}
