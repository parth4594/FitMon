import Foundation

enum SetType: String, Codable, CaseIterable, Hashable {
    case normal, warmup, dropset, failure

    /// Short badge shown in the SET column instead of the set number.
    var badge: String? {
        switch self {
        case .normal: return nil
        case .warmup: return "W"
        case .dropset: return "D"
        case .failure: return "F"
        }
    }

    var title: String {
        switch self {
        case .normal: return "Normal set"
        case .warmup: return "Warm-up"
        case .dropset: return "Drop set"
        case .failure: return "Failure"
        }
    }
}

struct WorkoutSet: Codable, Identifiable, Hashable {
    /// Client-generated; becomes raw.sets.set_id so re-syncs upsert instead of duplicating.
    var id = UUID()
    var type: SetType = .normal
    var weightKg: Double?
    var reps: Int?
    var rpe: Double?
    /// Rest actually taken after this set (filled when the next set starts or the timer ends).
    var restSeconds: Int?
    var completedAt: Date?

    var isCompleted: Bool { completedAt != nil }
    var volume: Double { (weightKg ?? 0) * Double(reps ?? 0) }
}

struct LoggedExercise: Codable, Identifiable, Hashable {
    var id = UUID()
    var exercise: Exercise
    var notes: String = ""
    var restSeconds: Int = 90
    var sets: [WorkoutSet] = [WorkoutSet()]
}

struct HeartRateSample: Codable, Hashable, Identifiable {
    var id: Date { date }
    let date: Date
    let bpm: Double
    let source: String // "healthkit" | "simulated"
}

enum SyncState: String, Codable {
    case pending, synced, failed
}

struct Workout: Codable, Identifiable, Hashable {
    /// Client-generated; becomes raw.workout_sessions.workout_session_id.
    var id = UUID()
    var title: String
    var notes: String = ""
    var startedAt: Date = .now
    var endedAt: Date?
    var exercises: [LoggedExercise] = []
    var heartRate: [HeartRateSample] = []
    var syncState: SyncState = .pending

    var completedSets: [WorkoutSet] { exercises.flatMap { $0.sets.filter(\.isCompleted) } }
    var volume: Double { completedSets.reduce(0) { $0 + $1.volume } }
    var duration: TimeInterval { (endedAt ?? .now).timeIntervalSince(startedAt) }
    var averageHeartRate: Double? {
        heartRate.isEmpty ? nil : heartRate.map(\.bpm).reduce(0, +) / Double(heartRate.count)
    }
    var maxHeartRate: Double? { heartRate.map(\.bpm).max() }
}

extension TimeInterval {
    /// 3725 → "1:02:05", 125 → "2:05"
    var clockString: String {
        let total = max(0, Int(self))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// 3725 → "1h 2m"
    var shortDuration: String {
        let total = max(0, Int(self))
        let h = total / 3600, m = (total % 3600) / 60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }
}
