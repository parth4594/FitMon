import SwiftUI

/// Feed of your own finished workouts with weekly summary.
struct HomeView: View {
    @EnvironmentObject private var store: WorkoutStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    weekSummary
                    if store.history.isEmpty {
                        ContentUnavailableView(
                            "No workouts yet",
                            systemImage: "figure.strengthtraining.traditional",
                            description: Text("Finished workouts show up here and sync to Supabase.")
                        )
                        .padding(.top, 40)
                    }
                    ForEach(store.history) { workout in
                        WorkoutHistoryCard(workout: workout)
                    }
                }
                .padding(14)
            }
            .background(Theme.background)
            .navigationTitle("FitMon")
        }
    }

    private var weekSummary: some View {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let thisWeek = store.history.filter { $0.startedAt >= weekStart }
        return HStack {
            StatBlock(label: "This week", value: "\(thisWeek.count) workouts", tint: Theme.accent)
            StatBlock(label: "Volume", value: "\(Int(thisWeek.reduce(0) { $0 + $1.volume })) kg")
            StatBlock(label: "Time", value: thisWeek.reduce(0) { $0 + $1.duration }.shortDuration)
        }
        .padding(14).fitmonCard()
    }
}

struct WorkoutHistoryCard: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.title).font(.headline)
                    Text(workout.startedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                syncBadge
            }
            HStack {
                StatBlock(label: "Time", value: workout.duration.shortDuration)
                StatBlock(label: "Volume", value: "\(Int(workout.volume)) kg")
                StatBlock(label: "Avg HR", value: workout.averageHeartRate.map { "\(Int($0)) bpm" } ?? "–", tint: Theme.heart)
            }
            Divider().overlay(Theme.separator)
            ForEach(workout.exercises) { logged in
                HStack(spacing: 10) {
                    ExerciseAvatar(exercise: logged.exercise, size: 28)
                    Text("\(logged.sets.filter(\.isCompleted).count) × \(logged.exercise.name)")
                        .font(.subheadline)
                    Spacer()
                    if let best = logged.sets.filter(\.isCompleted).max(by: { $0.volume < $1.volume }) {
                        Text(PreviousSet(weightKg: best.weightKg, reps: best.reps, rpe: best.rpe).label)
                            .font(.caption).foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
        .padding(14).fitmonCard()
    }

    @ViewBuilder private var syncBadge: some View {
        switch workout.syncState {
        case .synced:
            Label("Synced", systemImage: "checkmark.icloud").font(.caption).foregroundStyle(Theme.accent)
        case .pending:
            Label("On device", systemImage: "icloud.slash").font(.caption).foregroundStyle(Theme.textSecondary)
        case .failed:
            Label("Sync failed", systemImage: "exclamationmark.icloud").font(.caption).foregroundStyle(Theme.failure)
        }
    }
}
