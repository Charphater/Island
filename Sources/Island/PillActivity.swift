import SwiftUI

struct PillActivity: View {
    let layout: ScreenLayout
    @ObservedObject private var download = Transfer.shared
    let camera: Bool
    let microphone: Bool
    let player: Player?
    private var playing: Bool { player != nil }
    let cover: NSImage?
    @ObservedObject var timer: Countdown

    var body: some View {
        HStack(spacing: 0) {
            if timer.phase != .idle {
                HStack(spacing: 3) {
                    if !playing && !layout.hasNotch {
                        Image(systemName: timer.phase == .finished ? "bell.fill" : timer.phase == .paused ? "pause.fill" : "timer")
                            .font(.system(size: 11))
                    }
                    Text(timer.phase == .finished ? "Done" : timer.display)
                        .font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.8)
                }.foregroundStyle(timer.phase == .paused ? Color.gray : .orange)
            } else if playing {
                Group {
                    if let cover { Image(nsImage: cover).resizable().scaledToFill() }
                    else { Image(systemName: "music.note").font(.system(size: 12, weight: .bold)).foregroundStyle(.mint) }
                }
                .frame(width: 18, height: 18)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            else if download.task != nil {
                if let progress = download.progress {
                    ZStack {
                        Circle().stroke(.white.opacity(0.25), lineWidth: 2)
                        Circle().trim(from: 0, to: progress).stroke(.cyan, lineWidth: 2).rotationEffect(.degrees(-90))
                        Image(systemName: "arrow.down").font(.system(size: 10, weight: .bold))
                    }.frame(width: 17, height: 17)
                } else { Image(systemName: "arrow.down.circle").foregroundStyle(.cyan) }
            }
            Spacer(minLength: 0)
            if camera || microphone {
                Circle()
                    .fill(camera ? Color(red: 0.19, green: 0.82, blue: 0.35) : Color(red: 1, green: 0.58, blue: 0))
                    .frame(width: 7, height: 7)
                    .accessibilityLabel(camera ? "Camera in use" : "Microphone in use")
                    .padding(.trailing, playing ? 5 : 2)
            }
            if let player { MusicBars(player: player) }
        }
        .padding(.horizontal, layout.hasNotch || layout.topWidth < 130 ? 10 : 18)
        .frame(width: layout.collapsedSize.width, height: layout.activityHeight)
        .padding(.top, layout.notchHeight)
        .animation(.easeInOut(duration: 0.18), value: playing)
    }
}

private struct MusicBars: View {
    let player: Player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var meter = MusicMeter.shared

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { i in
                Capsule()
                    .fill(Color.white)
                    .frame(width: 2.5, height: 3 + CGFloat(meter.levels[i]) * 14)
            }
        }
        .frame(height: 17)
        .animation(reduceMotion ? nil : .linear(duration: 0.045), value: meter.levels)
        .onAppear { meter.start(reduceMotion ? nil : player) }
        .onChange(of: player) { meter.follow(reduceMotion ? nil : $0) }
        .onChange(of: reduceMotion) { meter.follow($0 ? nil : player) }
        .onDisappear { meter.stopIfUnused() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Music playing")
    }
}

@MainActor
private final class MusicMeter: ObservableObject {
    static let shared = MusicMeter()
    private var current: Player?
    @Published var levels: [Float] = [0.2, 0.6, 0.9, 0.6, 0.2]
    private var generation = 0
    private var capture: AnyObject?
    private var users = 0
    func start(_ player: Player?) {
        users += 1
        follow(player)
    }
    func stopIfUnused() {
        users -= 1
        if users == 0 { follow(nil) }
    }
    func follow(_ player: Player?) {
        guard current != player else { return }
        current = player
        generation += 1
        let token = generation
        capture = nil
        levels = [0.2, 0.6, 0.9, 0.6, 0.2]
        guard let player, #available(macOS 14.2, *) else { return }
        capture = PlayerTap(player: player) { [weak self] values in
            DispatchQueue.main.async {
                guard let self, self.generation == token else { return }
                self.levels = values
            }
        }
    }
}
