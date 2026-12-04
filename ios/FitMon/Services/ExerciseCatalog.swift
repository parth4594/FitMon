import Foundation

/// The exercise catalogue: bundled Resources/exercises.json (generated from the FitMon
/// Hevy + Strong history by ios/scripts/build_exercise_catalog.py), topped up with any
/// newer names from Supabase raw.exercises, plus each exercise's previous sets.
@MainActor
final class ExerciseCatalog: ObservableObject {
    @Published private(set) var exercises: [Exercise] = []
    @Published private(set) var previous: [String: [PreviousSet]] = [:]

    init(bundle: Bundle = .main) {
        if let url = bundle.url(forResource: "exercises", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([Exercise].self, from: data) {
            exercises = decoded
        }
    }

    var muscleGroups: [String] { Array(Set(exercises.map(\.muscleGroup))).sorted() }
    var equipment: [String] { Array(Set(exercises.map(\.equipment))).sorted() }

    func exercise(named name: String) -> Exercise? { exercises.first { $0.name == name } }

    func filtered(search: String, muscle: String?, equipment: String?) -> [Exercise] {
        exercises.filter { exercise in
            (search.isEmpty || exercise.name.localizedCaseInsensitiveContains(search))
                && (muscle == nil || exercise.muscleGroup == muscle)
                && (equipment == nil || exercise.equipment == equipment)
        }
    }

    /// Pull new exercise names and previous sets from Supabase. Silent no-op when offline
    /// or not configured — the bundled catalogue always works.
    func refresh(using service: SupabaseService) async {
        guard service.isConfigured else { return }
        if let names = try? await service.exerciseNames() {
            let known = Set(exercises.map(\.name))
            let extra = names.filter { !known.contains($0) }.map {
                Exercise(name: $0, muscleGroup: "Other", equipment: "Other", type: .weightReps)
            }
            exercises = (exercises + extra).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        if let sets = try? await service.previousSets() {
            previous = sets
        }
    }

    /// Merge sets from a workout just finished in the app, so PREVIOUS is right even before a refresh.
    func remember(_ workout: Workout) {
        for logged in workout.exercises {
            let done = logged.sets.filter(\.isCompleted)
            guard !done.isEmpty else { continue }
            previous[logged.exercise.name] = done.map { PreviousSet(weightKg: $0.weightKg, reps: $0.reps, rpe: $0.rpe) }
        }
    }
}
