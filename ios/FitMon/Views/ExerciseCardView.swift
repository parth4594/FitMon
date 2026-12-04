import SwiftUI

struct ExerciseCardView: View {
    @Binding var logged: LoggedExercise
    @EnvironmentObject private var store: WorkoutStore
    @EnvironmentObject private var catalog: ExerciseCatalog

    private static let restOptions = [0, 30, 45, 60, 90, 120, 150, 180, 240, 300]

    var body: some View {
        let previous = catalog.previous[logged.exercise.name] ?? []
        VStack(alignment: .leading, spacing: 10) {
            header
            TextField("Add notes here…", text: $logged.notes, axis: .vertical)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            restTimerMenu
            columnHeaders
            ForEach($logged.sets) { $set in
                let index = logged.sets.firstIndex { $0.id == set.id } ?? 0
                let previousSet = index < previous.count ? previous[index] : nil
                SetRowView(
                    number: numberLabel(at: index),
                    set: $set,
                    previous: previousSet,
                    showWeight: logged.exercise.type.usesWeight,
                    onToggle: { store.toggleComplete(setID: set.id, in: logged.id, previous: previousSet) },
                    onDelete: { store.removeSet(set.id, from: logged.id) }
                )
            }
            Button { store.addSet(to: logged.id) } label: {
                Label("Add Set", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.bordered)
            .tint(Theme.textSecondary)
        }
        .padding(14)
        .fitmonCard()
    }

    private var header: some View {
        HStack(spacing: 10) {
            ExerciseAvatar(exercise: logged.exercise, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(logged.exercise.name).font(.headline).foregroundStyle(Theme.accent)
                Text(logged.exercise.muscleGroup).font(.caption).foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Menu {
                Button("Remove Exercise", systemImage: "xmark", role: .destructive) { store.removeExercise(logged.id) }
            } label: {
                Image(systemName: "ellipsis").padding(8).foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var restTimerMenu: some View {
        Menu {
            ForEach(Self.restOptions, id: \.self) { seconds in
                Button(seconds == 0 ? "Off" : TimeInterval(seconds).clockString) {
                    store.setRestSeconds(seconds, for: logged.id)
                }
            }
        } label: {
            Label(
                logged.restSeconds == 0 ? "Rest Timer: Off" : "Rest Timer: \(TimeInterval(logged.restSeconds).clockString)",
                systemImage: "timer"
            )
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.accent)
        }
    }

    private var columnHeaders: some View {
        HStack(spacing: 6) {
            Text("SET").frame(width: 34)
            Text("PREVIOUS").frame(maxWidth: .infinity, alignment: .leading)
            if logged.exercise.type.usesWeight { Text("KG").frame(width: 58) }
            Text("REPS").frame(width: 50)
            Text("RPE").frame(width: 42)
            Image(systemName: "checkmark").frame(width: 34)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Theme.textTertiary)
    }

    /// Working sets are numbered 1, 2, 3…; warm-up / drop / failure sets show a letter.
    private func numberLabel(at index: Int) -> String {
        let set = logged.sets[index]
        if let badge = set.type.badge { return badge }
        let working = logged.sets[...index].filter { $0.type == .normal }.count
        return "\(working)"
    }
}
