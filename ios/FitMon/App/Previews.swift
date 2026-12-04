import SwiftUI

#if DEBUG
/// Sample state for Xcode canvas previews (⌥⌘↩ in Xcode).
@MainActor
enum PreviewData {
    static func environment<V: View>(_ view: V, withActiveWorkout: Bool = true) -> some View {
        let catalog = ExerciseCatalog()
        let store = WorkoutStore(heartRate: HeartRateMonitor(forceSimulated: true),
                                 fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("preview.json"))
        if withActiveWorkout {
            let picks = ["Lat Pulldown (Machine)", "Seated Row (Machine)"].compactMap { catalog.exercise(named: $0) }
            store.startWorkout(title: "Pull", exercises: picks)
            if var workout = store.active {
                workout.exercises[0].sets = [
                    WorkoutSet(type: .warmup, weightKg: 50, reps: 12, completedAt: .now),
                    WorkoutSet(weightKg: 88, reps: 11, rpe: 8, completedAt: .now),
                    WorkoutSet(weightKg: 88, reps: nil),
                ]
                store.active = workout
            }
        }
        return view
            .environmentObject(catalog)
            .environmentObject(store)
            .environmentObject(store.heartRate)
            .environmentObject(store.restTimer)
            .preferredColorScheme(.dark)
            .tint(Theme.accent)
    }
}

#Preview("Log workout") { PreviewData.environment(ActiveWorkoutView(isPresented: .constant(true))) }
#Preview("Tabs") { PreviewData.environment(RootTabView(), withActiveWorkout: false) }
#Preview("Exercise picker") { PreviewData.environment(ExercisePickerView { _ in }) }
#Preview("RPE") { RPEPickerSheet(rpe: .constant(8.5), summary: "88 kg × 11 reps").preferredColorScheme(.dark) }
#endif
