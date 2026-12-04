import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Rest countdown that starts automatically when a set is ticked off.
@MainActor
final class RestTimer: ObservableObject {
    @Published private(set) var endsAt: Date?
    @Published private(set) var total: TimeInterval = 0
    @Published private(set) var remaining: TimeInterval = 0
    /// Called with the seconds actually rested when the timer finishes or is skipped.
    var onFinish: ((Int) -> Void)?

    private var startedAt: Date?
    private var ticker: Task<Void, Never>?

    var isActive: Bool { endsAt != nil }
    var progress: Double { total > 0 ? max(0, min(1, remaining / total)) : 0 }

    func start(seconds: Int) {
        finish(notify: true) // close out any running rest first
        guard seconds > 0 else { return }
        startedAt = .now
        total = TimeInterval(seconds)
        endsAt = .now.addingTimeInterval(total)
        remaining = total
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, let endsAt = self.endsAt else { return }
                self.remaining = endsAt.timeIntervalSinceNow
                if self.remaining <= 0 {
                    #if canImport(UIKit)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    #endif
                    self.finish(notify: true)
                    return
                }
            }
        }
    }

    func adjust(by seconds: Int) {
        guard let current = endsAt else { return }
        let updated = current.addingTimeInterval(TimeInterval(seconds))
        total = max(1, total + TimeInterval(seconds))
        endsAt = updated
        remaining = updated.timeIntervalSinceNow
        if remaining <= 0 { finish(notify: true) }
    }

    func skip() { finish(notify: true) }

    private func finish(notify: Bool) {
        ticker?.cancel()
        ticker = nil
        if notify, let startedAt, endsAt != nil {
            onFinish?(Int(Date.now.timeIntervalSince(startedAt)))
        }
        startedAt = nil
        endsAt = nil
        remaining = 0
    }
}
