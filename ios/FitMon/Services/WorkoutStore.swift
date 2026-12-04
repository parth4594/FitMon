import Foundation

/// Owns the active workout and the history of finished ones.
///
/// Finished workouts are saved to a local JSON file first (so nothing is lost offline),
/// then pushed to Supabase. A workout stays `pending` until Supabase confirms it, and
/// pending/failed workouts are retried on launch and from the Profile tab. Because the
/// server side upserts on the workout's UUID, a retry can never create a duplicate.
@MainActor
final class WorkoutStore: ObservableObject {
    @Published var active: Workout?
    @Published private(set) var history: [Workout] = []
    @Published private(set) var lastSyncError: String?
    @Published var defaultRestSeconds: Int {
        didSet { UserDefaults.standard.set(defaultRestSeconds, forKey: "defaultRestSeconds") }
    }

    let restTimer = RestTimer()
    let heartRate: HeartRateMonitor
    let service: SupabaseService
    private var restingSetID: UUID?
    private let fileURL: URL

    init(service: SupabaseService = SupabaseService(), heartRate: HeartRateMonitor = HeartRateMonitor(), fileURL: URL? = nil) {
        self.service = service
        self.heartRate = heartRate
        self.fileURL = fileURL ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("workouts.json")
        let storedRest = UserDefaults.standard.integer(forKey: "defaultRestSeconds")
        defaultRestSeconds = storedRest > 0 ? storedRest : 90
        load()
        restTimer.onFinish = { [weak self] seconds in self?.recordRest(seconds) }
    }

    // MARK: - Active workout

    func startWorkout(title: String? = nil, exercises: [Exercise] = []) {
        let hour = Calendar.current.component(.hour, from: .now)
        let defaultTitle = hour < 12 ? "Morning Workout" : hour < 17 ? "Afternoon Workout" : "Evening Workout"
        var workout = Workout(title: title ?? defaultTitle)
        workout.exercises = exercises.map { LoggedExercise(exercise: $0, restSeconds: defaultRestSeconds) }
        active = workout
        heartRate.start(from: workout.startedAt)
    }

    func addExercises(_ exercises: [Exercise], previous: [String: [PreviousSet]]) {
        for exercise in exercises {
            // Pre-fill as many sets as last time (Hevy-style), values left for the user to confirm.
            let count = max(1, previous[exercise.name]?.count ?? 1)
            let sets = (0..<count).map { _ in WorkoutSet() }
            active?.exercises.append(LoggedExercise(exercise: exercise, restSeconds: defaultRestSeconds, sets: sets))
        }
    }

    func removeExercise(_ id: LoggedExercise.ID) {
        active?.exercises.removeAll { $0.id == id }
    }

    func addSet(to exerciseID: LoggedExercise.ID) {
        guard let e = exerciseIndex(exerciseID) else { return }
        // Copy the last set's numbers so a straight set is one tap.
        var new = WorkoutSet()
        if let last = active?.exercises[e].sets.last {
            new.weightKg = last.weightKg
            new.reps = last.reps
        }
        active?.exercises[e].sets.append(new)
    }

    func removeSet(_ setID: WorkoutSet.ID, from exerciseID: LoggedExercise.ID) {
        guard let e = exerciseIndex(exerciseID) else { return }
        active?.exercises[e].sets.removeAll { $0.id == setID }
    }

    /// Tick / untick a set. Ticking fills empty fields from PREVIOUS, starts the rest timer
    /// and nudges the (simulated) heart rate.
    func toggleComplete(setID: WorkoutSet.ID, in exerciseID: LoggedExercise.ID, previous: PreviousSet?) {
        guard let e = exerciseIndex(exerciseID),
              let s = active?.exercises[e].sets.firstIndex(where: { $0.id == setID }),
              var set = active?.exercises[e].sets[s] else { return }
        if set.isCompleted {
            set.completedAt = nil
        } else {
            if set.weightKg == nil { set.weightKg = previous?.weightKg }
            if set.reps == nil { set.reps = previous?.reps }
            set.completedAt = .now
            restTimer.start(seconds: active?.exercises[e].restSeconds ?? defaultRestSeconds)
            restingSetID = set.id
            heartRate.noteSetCompleted()
        }
        active?.exercises[e].sets[s] = set
    }

    func setRestSeconds(_ seconds: Int, for exerciseID: LoggedExercise.ID) {
        guard let e = exerciseIndex(exerciseID) else { return }
        active?.exercises[e].restSeconds = seconds
    }

    func discardWorkout() {
        restTimer.skip()
        heartRate.stop()
        active = nil
    }

    func finishWorkout(title: String, notes: String) async {
        guard var workout = active else { return }
        restTimer.skip()
        workout = active ?? workout // pick up rest recorded by skip()
        heartRate.stop()
        workout.title = title
        workout.notes = notes
        workout.endedAt = .now
        workout.heartRate = heartRate.samples.filter { $0.date >= workout.startedAt.addingTimeInterval(-60) }
        // Drop exercises where nothing was ticked off.
        workout.exercises = workout.exercises.filter { $0.sets.contains(where: \.isCompleted) }
        active = nil
        history.insert(workout, at: 0)
        save()
        await sync(workout.id)
    }

    // MARK: - Sync

    func syncPending() async {
        for workout in history where workout.syncState != .synced {
            await sync(workout.id)
        }
    }

    var pendingCount: Int { history.filter { $0.syncState != .synced }.count }

    private func sync(_ id: Workout.ID) async {
        guard let index = history.firstIndex(where: { $0.id == id }) else { return }
        guard service.isConfigured else { lastSyncError = SupabaseService.ServiceError.notConfigured.localizedDescription; return }
        do {
            try await service.logWorkout(history[index])
            history[index].syncState = .synced
            lastSyncError = nil
        } catch {
            history[index].syncState = .failed
            lastSyncError = error.localizedDescription
        }
        save()
    }

    // MARK: - Helpers

    private func recordRest(_ seconds: Int) {
        guard let restingSetID, var workout = active else { return }
        for e in workout.exercises.indices {
            if let s = workout.exercises[e].sets.firstIndex(where: { $0.id == restingSetID }) {
                workout.exercises[e].sets[s].restSeconds = seconds
            }
        }
        active = workout
        self.restingSetID = nil
    }

    private func exerciseIndex(_ id: LoggedExercise.ID) -> Int? {
        active?.exercises.firstIndex { $0.id == id }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        history = (try? decoder.decode([Workout].self, from: data)) ?? []
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try? encoder.encode(history).write(to: fileURL, options: .atomic)
    }
}
