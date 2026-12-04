import Foundation

/// How a set for this exercise is logged. Mirrors `type` in Resources/exercises.json.
enum ExerciseKind: String, Codable, Hashable {
    case weightReps = "weight_reps"
    case bodyweightReps = "bodyweight_reps"
    case duration
    case cardio

    var usesWeight: Bool { self == .weightReps }
}

/// One entry of the exercise catalogue (bundled JSON, refreshed from Supabase).
struct Exercise: Codable, Identifiable, Hashable {
    var id: String { name }
    let name: String
    let muscleGroup: String
    let equipment: String
    let type: ExerciseKind

    /// Initials shown in the round exercise avatar (e.g. "LP" for Lat Pulldown).
    var initials: String {
        let words = name
            .replacingOccurrences(of: "(", with: " ")
            .split(separator: " ")
            .filter { $0.first?.isLetter == true }
        return words.prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
}

/// A set from the most recent session of an exercise — feeds the PREVIOUS column.
struct PreviousSet: Codable, Hashable {
    let weightKg: Double?
    let reps: Int?
    let rpe: Double?

    var label: String {
        guard let reps else { return "—" }
        var text = weightKg.map { "\($0.cleanString) kg × \(reps)" } ?? "\(reps) reps"
        if let rpe { text += " @\(rpe.cleanString)" }
        return text
    }
}

extension Double {
    /// 60.0 → "60", 62.5 → "62.5"
    var cleanString: String {
        truncatingRemainder(dividingBy: 1) == 0 ? String(Int(self)) : String(format: "%.1f", self)
    }
}
