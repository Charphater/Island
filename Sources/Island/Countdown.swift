import Foundation
import Combine

@MainActor
final class Countdown: ObservableObject {
    enum Phase { case idle, running, paused, finished }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var seconds = 300
    private var original = 300
    private var remaining: Duration = .zero
    private var deadline: ContinuousClock.Instant?
    private var task: Task<Void, Never>?
    var onFinish: (() -> Void)?

    var fraction: CGFloat { CGFloat(seconds) / CGFloat(original) }
    var display: String { String(format: "%02d:%02d", seconds / 60, seconds % 60) }

    func select(_ duration: Int) {
        guard phase == .idle else { return }
        original = min(5999, max(1, duration))
        seconds = original
    }

    func start() {
        guard phase != .running else { return }
        let end = ContinuousClock.now + (phase == .paused ? remaining : .seconds(original))
        deadline = end
        phase = .running
        update()
    }

    func pause() {
        guard let deadline else { return }
        remaining = ContinuousClock.now.duration(to: deadline)
        if remaining <= .zero { finish(); return }
        stopClock()
        seconds = rounded(remaining)
        phase = .paused
    }

    func reset() {
        stopClock()
        phase = .idle
        seconds = original
    }

    private func rounded(_ time: Duration) -> Int {
        let parts = time.components
        return Int(parts.seconds) + (parts.attoseconds > 0 ? 1 : 0)
    }

    // Schedule just the next displayed second. The clock advances through sleep.
    private func update() {
        guard let deadline else { return }
        let left = ContinuousClock.now.duration(to: deadline)
        guard left > .zero else { finish(); return }
        seconds = rounded(left)
        let next = deadline - Duration.seconds(seconds - 1)
        task = Task { [weak self] in
            do { try await ContinuousClock().sleep(until: next) } catch { return }
            guard !Task.isCancelled else { return }
            self?.update()
        }
    }

    private func stopClock() {
        task?.cancel()
        task = nil
        deadline = nil
    }

    private func finish() {
        stopClock()
        seconds = 0
        phase = .finished
        onFinish?()
    }
}
