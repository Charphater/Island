import Foundation
@main struct CountdownTests {
    @MainActor static func main() async throws {
        let timer = Countdown()
        var finishes = 0
        timer.onFinish = { finishes += 1 }
        timer.select(2)
        timer.start()
        try await Task.sleep(for: .milliseconds(1150))
        precondition(timer.display == "00:01")
        timer.pause()
        try await Task.sleep(for: .milliseconds(1100))
        precondition(timer.phase == .paused && timer.seconds == 1 && finishes == 0)
        timer.start()
        try await Task.sleep(for: .milliseconds(1200))
        precondition(timer.phase == .finished && timer.seconds == 0 && finishes == 1)
        timer.start()
        precondition(timer.seconds == 2)
        timer.reset()
        precondition(timer.phase == .idle && timer.seconds == 2)
        print("PASS: live countdown, pause, resume, completion, restart and reset")
    }
}
