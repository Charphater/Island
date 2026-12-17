import SwiftUI

struct TimerStrip: View {
    @ObservedObject var timer: Countdown
    private var running: Bool { timer.phase == .running }
    private var done: Bool { timer.phase == .finished }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 13) {
                ZStack {
                    Circle().stroke(.orange.opacity(0.2), lineWidth: 3)
                    Circle().trim(from: 0, to: timer.fraction)
                        .stroke(.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: done ? "bell.fill" : "timer").font(.system(size: 18, weight: .medium))
                }.frame(width: 40, height: 40).foregroundStyle(.orange).padding(.leading, 3)
                Text(done ? "Time’s up" : timer.display)
                    .font(.system(size: done ? 28 : 38, weight: .medium, design: .rounded))
                    .monospacedDigit().foregroundStyle(.orange)
                Spacer()
                if timer.phase != .idle {
                    ActionChip(title: done ? "Dismiss" : "Cancel", icon: "xmark", accent: true, tint: .white.opacity(0.8)) { timer.reset() }
                }
                Button { running ? timer.pause() : timer.start() } label: {
                    Image(systemName: running ? "pause.fill" : done ? "arrow.clockwise" : "play.fill")
                        .font(.system(size: 20, weight: .semibold)).foregroundStyle(.orange)
                        .frame(width: 48, height: 48).background(.orange.opacity(0.2), in: Circle())
                }.buttonStyle(.plain).help(running ? "Pause" : timer.phase == .paused ? "Resume" : "Start")
            }
            if timer.phase == .idle {
                HStack(spacing: 6) {
                    ForEach([10,60,300,1500], id: \.self) { duration in
                        Button { timer.select(duration) } label: {
                            Text(duration == 10 ? "10s" : "\(duration / 60)m")
                                .font(.system(size: 13, weight: .medium))
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .foregroundStyle(timer.seconds == duration ? Color.orange : .white)
                                .background(timer.seconds == duration ? Color.orange.opacity(0.18) : Color.white.opacity(0.09), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                    adjust(-60)
                    adjust(60)
                }
            }
        }
    }

    private func adjust(_ amount: Int) -> some View {
        Button { timer.select(timer.seconds + amount) } label: {
            Image(systemName: amount > 0 ? "plus" : "minus")
                .font(.system(size: 13, weight: .medium)).frame(width: 32, height: 30).contentShape(Rectangle())
        }.buttonStyle(.plain).help(amount > 0 ? "Add one minute" : "Subtract one minute")
        .disabled(amount < 0 ? timer.seconds <= 60 : timer.seconds > 5939)
    }
}
