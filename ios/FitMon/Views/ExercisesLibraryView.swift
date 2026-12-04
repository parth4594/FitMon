import SwiftUI

/// Browse the full FitMon exercise catalogue, grouped by muscle.
struct ExercisesLibraryView: View {
    @EnvironmentObject private var catalog: ExerciseCatalog
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(catalog.muscleGroups, id: \.self) { group in
                    let items = catalog.filtered(search: search, muscle: group, equipment: nil)
                    if !items.isEmpty {
                        Section(group) {
                            ForEach(items) { exercise in
                                HStack(spacing: 12) {
                                    ExerciseAvatar(exercise: exercise, size: 36)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(exercise.name)
                                        Text(exercise.equipment).font(.caption).foregroundStyle(Theme.textSecondary)
                                    }
                                    Spacer()
                                    if let sets = catalog.previous[exercise.name], let top = sets.max(by: { ($0.weightKg ?? 0) < ($1.weightKg ?? 0) }) {
                                        Text(top.label).font(.caption).foregroundStyle(Theme.textTertiary)
                                    }
                                }
                                .listRowBackground(Theme.card)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .searchable(text: $search, prompt: "Search \(catalog.exercises.count) exercises")
            .navigationTitle("Exercises")
        }
    }
}
