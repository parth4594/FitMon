import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

/// Streams heart rate during a workout.
///
/// * On a real iPhone: reads `heartRate` samples written to Apple Health by the Apple
///   Watch via an `HKAnchoredObjectQuery`, which fires again whenever the Watch syncs
///   new samples. The Watch samples every few seconds while a workout is running on it
///   (e.g. "Traditional Strength Training" in the Workout app); otherwise only every few
///   minutes. A companion watchOS app with a mirrored `HKWorkoutSession` is the planned
///   next step for true second-by-second streaming.
/// * In the Simulator (no Health data, no Watch): a simulated feed that rises while you
///   work a set and recovers while you rest, so the UI can be exercised end to end.
@MainActor
final class HeartRateMonitor: ObservableObject {
    enum Mode: String { case healthKit = "Apple Watch", simulated = "Simulated" }
    enum Authorization { case unknown, authorized, denied, unavailable }

    @Published private(set) var currentBPM: Double?
    @Published private(set) var samples: [HeartRateSample] = []
    @Published private(set) var authorization: Authorization = .unknown
    @Published private(set) var isRunning = false
    let mode: Mode

    private var simulationTask: Task<Void, Never>?
    private var effort: Double = 0 // 0 = resting, 1 = hard set; nudged by the workout store

    #if canImport(HealthKit)
    private let healthStore = HKHealthStore()
    private var query: HKAnchoredObjectQuery?
    #endif

    init(forceSimulated: Bool = false) {
        #if targetEnvironment(simulator)
        mode = .simulated
        #else
        mode = forceSimulated ? .simulated : .healthKit
        #endif
        #if canImport(HealthKit)
        if mode == .healthKit, !HKHealthStore.isHealthDataAvailable() { authorization = .unavailable }
        #endif
    }

    // MARK: - Authorization

    func requestAuthorization() async {
        guard mode == .healthKit else { authorization = .authorized; return }
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else { authorization = .unavailable; return }
        let heartRate = HKQuantityType(.heartRate)
        do {
            try await healthStore.requestAuthorization(toShare: [], read: [heartRate])
            // HealthKit never reveals whether *read* access was granted; samples simply
            // won't arrive if it was denied. Treat a completed request as authorized.
            authorization = .authorized
        } catch {
            authorization = .denied
        }
        #endif
    }

    // MARK: - Streaming

    func start(from start: Date) {
        stop()
        samples = []
        currentBPM = nil
        isRunning = true
        switch mode {
        case .simulated: startSimulation()
        case .healthKit: startHealthKitQuery(from: start)
        }
    }

    func stop() {
        isRunning = false
        simulationTask?.cancel()
        simulationTask = nil
        #if canImport(HealthKit)
        if let query { healthStore.stop(query) }
        query = nil
        #endif
    }

    /// Called by the workout store: a set was just completed (effort spikes) or rest began.
    func noteSetCompleted() { effort = 1 }

    // MARK: - HealthKit

    private func startHealthKitQuery(from start: Date) {
        #if canImport(HealthKit)
        let type = HKQuantityType(.heartRate)
        let predicate = HKQuery.predicateForSamples(withStart: start.addingTimeInterval(-60), end: nil)
        let handler: (HKAnchoredObjectQuery, [HKSample]?, [HKDeletedObject]?, HKQueryAnchor?, Error?) -> Void = {
            [weak self] _, newSamples, _, _, _ in
            let unit = HKUnit.count().unitDivided(by: .minute())
            let mapped = (newSamples as? [HKQuantitySample] ?? []).map {
                HeartRateSample(date: $0.endDate, bpm: $0.quantity.doubleValue(for: unit), source: "healthkit")
            }
            guard !mapped.isEmpty else { return }
            Task { @MainActor in self?.append(mapped) }
        }
        let query = HKAnchoredObjectQuery(type: type, predicate: predicate, anchor: nil, limit: HKObjectQueryNoLimit, resultsHandler: handler)
        query.updateHandler = handler
        healthStore.execute(query)
        self.query = query
        #endif
    }

    private func append(_ new: [HeartRateSample]) {
        let known = Set(samples.map(\.date))
        samples.append(contentsOf: new.filter { !known.contains($0.date) })
        samples.sort { $0.date < $1.date }
        currentBPM = samples.last?.bpm
    }

    // MARK: - Simulation

    private func startSimulation() {
        var bpm = 92.0
        simulationTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                // Target drifts between ~95 bpm (rested) and ~155 bpm (hard set).
                let target = 95 + 60 * self.effort
                bpm += (target - bpm) * 0.18 + Double.random(in: -2.5...2.5)
                self.effort = max(0, self.effort - 0.05) // recover during rest
                self.append([HeartRateSample(date: .now, bpm: bpm.rounded(), source: "simulated")])
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
