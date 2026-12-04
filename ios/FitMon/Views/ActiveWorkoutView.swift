import SwiftUI

/// The live logging screen: running clock, volume, live heart rate, exercise cards with
/// set tables, and the rest timer pinned to the bottom.
struct ActiveWorkoutView: View {
    @Binding var isPresented: Bool
    @EnvironmentObject private var store: WorkoutStore
    @EnvironmentObject private var catalog: ExerciseCatalog
    @EnvironmentObject private var heartRate: HeartRateMonitor
    @EnvironmentObject private var restTimer: RestTimer
    @State private var showPicker = false
    @State private var showFinish = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            Group {
                if let workout = Binding($store.active) {
                    content(workout)
                } else {
                    Color.clear
                }
            }
            .background(Theme.background)
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background, for: .navigationBar)
        }
        .sheet(isPresented: $showPicker) {
            ExercisePickerView { picked in store.addExercises(picked, previous: catalog.previous) }
        }
        .sheet(isPresented: $showFinish) { FinishWorkoutView() }
        .confirmationDialog("Discard this workout?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard Workout", role: .destructive) { store.discardWorkout() }
        } message: {
            Text("Nothing from this session will be saved.")
        }
    }

    private func content(_ workout: Binding<Workout>) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                statsStrip(workout.wrappedValue)
                ForEach(workout.exercises) { $logged in
                    ExerciseCardView(logged: $logged)
                }
                if workout.wrappedValue.exercises.isEmpty { emptyState }
                Button { showPicker = true } label: {
                    Label("Add Exercise", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.black)
                HStack(spacing: 12) {
                    Button("Settings") {}.buttonStyle(.bordered).tint(Theme.textSecondary).disabled(true)
                    Button("Discard Workout", role: .destructive) { confirmDiscard = true }
                        .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)
                Spacer(minLength: restTimer.isActive ? 120 : 40)
            }
            .padding(.horizontal, 14)
        }
        .scrollDismissesKeyboard(.interactively)
        .overlay(alignment: .bottom) {
            if restTimer.isActive {
                RestTimerBar().padding(.horizontal, 12).padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: restTimer.isActive)
    }

    private func statsStrip(_ workout: Workout) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            HStack(alignment: .top) {
                StatBlock(label: "Duration", value: workout.duration.clockString, tint: Theme.accent)
                StatBlock(label: "Volume", value: "\(Int(workout.volume)) kg")
                StatBlock(label: "Sets", value: "\(workout.completedSets.count)")
                HeartRateBadge()
            }
            .padding(.vertical, 10)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "dumbbell").font(.largeTitle).foregroundStyle(Theme.textTertiary)
            Text("Get started").font(.headline)
            Text("Add an exercise to start your workout").font(.subheadline).foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, 40)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { isPresented = false } label: { Image(systemName: "chevron.down") }
                .tint(Theme.textPrimary)
        }
        ToolbarItem(placement: .principal) {
            Text("Log Workout").font(.headline)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Finish") { showFinish = true }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.black)
                .disabled(store.active?.completedSets.isEmpty ?? true)
        }
    }
}

/// Live BPM with a beating heart; shows the source (Apple Watch / Simulated).
struct HeartRateBadge: View {
    @EnvironmentObject private var heartRate: HeartRateMonitor
    @State private var beat = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(heartRate.mode == .simulated ? "Heart · sim" : "Heart · Watch")
                .font(.caption).foregroundStyle(Theme.textSecondary)
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(Theme.heart)
                    .scaleEffect(beat ? 1.15 : 0.9)
                    .animation(.easeInOut(duration: 60 / max(heartRate.currentBPM ?? 70, 40) / 2).repeatForever(), value: beat)
                Text(heartRate.currentBPM.map { "\(Int($0))" } ?? "--")
                    .font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Theme.heart)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { beat = true }
    }
}
