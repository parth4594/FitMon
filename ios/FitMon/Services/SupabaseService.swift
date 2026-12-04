import Foundation

/// Talks to Supabase over plain HTTPS (PostgREST + GoTrue) — no SDK, no ORM.
///
/// Every write goes through the `public.fitmon_log_workout(payload jsonb)` Postgres
/// function (utils/create_app_api.sql), which upserts into the `raw` schema with
/// `ON CONFLICT ... DO UPDATE` keyed on the client-generated UUIDs, so retrying a
/// sync is always safe. The functions are only executable by the `authenticated`
/// role, so the app signs in with the Supabase Auth user from Secrets.xcconfig.
actor SupabaseService {
    enum ServiceError: LocalizedError {
        case notConfigured
        case http(Int, String)

        var errorDescription: String? {
            switch self {
            case .notConfigured: return "Supabase is not configured (Config/Secrets.xcconfig)."
            case let .http(code, body): return "Supabase returned \(code): \(body)"
            }
        }
    }

    private let config: AppConfig
    private let session: URLSession
    private var accessToken: String?
    private var tokenExpiry: Date = .distantPast

    init(config: AppConfig = .current, session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    nonisolated var isConfigured: Bool { config.isSupabaseConfigured }

    // MARK: - Public API

    func logWorkout(_ workout: Workout) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["payload": Self.payload(for: workout)])
        _ = try await rpc("fitmon_log_workout", body: body)
    }

    func exerciseNames() async throws -> [String] {
        struct Row: Decodable { let exercise_name: String }
        let data = try await rpc("fitmon_exercise_catalog", body: Data("{}".utf8))
        return try JSONDecoder().decode([Row].self, from: data).map(\.exercise_name)
    }

    /// Exercise name → sets of its most recent session (any source: Hevy, Strong, this app).
    func previousSets() async throws -> [String: [PreviousSet]] {
        struct Row: Decodable {
            let exercise_name: String
            let weight_kg: Double?
            let reps: Int?
            let rpe: Double?
        }
        let data = try await rpc("fitmon_previous_sets", body: Data("{}".utf8))
        let rows = try JSONDecoder().decode([Row].self, from: data)
        return Dictionary(grouping: rows, by: \.exercise_name).mapValues { rows in
            rows.map { PreviousSet(weightKg: $0.weight_kg, reps: $0.reps, rpe: $0.rpe) }
        }
    }

    // MARK: - Payload (shape documented in utils/create_app_api.sql)

    static func payload(for workout: Workout) -> [String: Any] {
        let iso = ISO8601DateFormatter()
        func opt(_ value: Any?) -> Any { value ?? NSNull() }
        return [
            "workout_session_id": workout.id.uuidString.lowercased(),
            "title": workout.title,
            "notes": workout.notes,
            "started_at": iso.string(from: workout.startedAt),
            "ended_at": opt(workout.endedAt.map(iso.string(from:))),
            "duration_seconds": Int(workout.duration),
            "exercises": workout.exercises.map { logged in
                [
                    "exercise_name": logged.exercise.name,
                    "exercise_notes": logged.notes,
                    "sets": logged.sets.enumerated().filter { $0.element.isCompleted }.map { index, set in
                        [
                            "set_id": set.id.uuidString.lowercased(),
                            "set_number": index + 1,
                            "set_type": set.type.rawValue,
                            "weight_kg": opt(set.weightKg),
                            "reps": opt(set.reps),
                            "rpe": opt(set.rpe),
                            "rest_seconds": opt(set.restSeconds),
                            "completed_at": opt(set.completedAt.map(iso.string(from:))),
                        ] as [String: Any]
                    },
                ] as [String: Any]
            },
            "heart_rate": workout.heartRate.map {
                ["sampled_at": iso.string(from: $0.date), "bpm": $0.bpm, "source": $0.source] as [String: Any]
            },
        ]
    }

    // MARK: - HTTP

    private func rpc(_ function: String, body: Data) async throws -> Data {
        guard let base = config.supabaseURL, config.isSupabaseConfigured else { throw ServiceError.notConfigured }
        var request = URLRequest(url: base.appendingPathComponent("rest/v1/rpc/\(function)"))
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(try await token())", forHTTPHeaderField: "Authorization")
        return try await send(request)
    }

    private func token() async throws -> String {
        if let accessToken, tokenExpiry > .now.addingTimeInterval(60) { return accessToken }
        guard let base = config.supabaseURL else { throw ServiceError.notConfigured }
        var components = URLComponents(url: base.appendingPathComponent("auth/v1/token"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "grant_type", value: "password")]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "email": config.supabaseEmail, "password": config.supabasePassword,
        ])
        struct TokenResponse: Decodable { let access_token: String; let expires_in: Double }
        let response = try JSONDecoder().decode(TokenResponse.self, from: try await send(request))
        accessToken = response.access_token
        tokenExpiry = .now.addingTimeInterval(response.expires_in)
        return response.access_token
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ServiceError.http(status, String(decoding: data.prefix(300), as: UTF8.self))
        }
        return data
    }
}
