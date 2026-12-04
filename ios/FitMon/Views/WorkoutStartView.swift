import SwiftUI

/// Workout tab: quick start and routines built from your most-used exercises.
struct WorkoutStartView: View {
    @Binding var showActive: Bool
    @EnvironmentObject private var store: WorkoutStore
    @EnvironmentObject private var catalog: ExerciseCatalog

    /// Starter routines made of exercises from your own FitMon history.
    private struct Routine { let name: String; let exercises: [String] }
    private let routines = [
        Routine(name: "Push", exercises: ["Chest Press (Machine)", "Chest Fly (Machine)", "Lateral Raise (Cable)", "Triceps Pushdown"]),
        Routine(name: "Pull", exercises: ["Lat Pulldown (Machine)", "Seated Row (Machine)", "Face Pull (Cable)", "Bicep Curl (Cable)"]),
        Routine(name: "Legs & Core", exercises: ["Seated Leg Press (Machine)", "Leg Extension (Machine)", "Seated Leg Curl (Machine)", "Hip Thrust (Machine)", "Crunch (Machine)"]),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Quick Start").font(.headline)
                    Button { start() } label: {
                        Label(store.active == nil ? "Start Empty Workout" : "Resume Workout", systemImage: store.active == nil ? "plus" : "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(.black)

                    Text("Routines").font(.headline)
                    ForEach(routines, id: \.name) { routine in
                        routineCard(routine.name, exercises: routine.exercises.compactMap { catalog.exercise(named: $0) })
                    }
                }
                .padding(14)
            }
            .background(Theme.background)
            .navigationTitle("Workout")
        }
    }

    private func routineCard(_ name: String, exercises: [Exercise]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.title3.weight(.bold))
            Text(exercises.map(\.name).joined(separator: ", "))
                .font(.subheadline).foregroundStyle(Theme.textSecondary).lineLimit(2)
            Button { start(name: name, exercises: exercises) } label: {
                Text("Start Routine").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.bordered)
            .disabled(store.active != nil)
        }
        .padding(14).fitmonCard()
    }

    private func start(name: String? = nil, exercises: [Exercise] = []) {
        if store.active == nil {
            store.startWorkout(title: name)
            store.addExercises(exercises, previous: catalog.previous)
        }
        showActive = true
    }
}
