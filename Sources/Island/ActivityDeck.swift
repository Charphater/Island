import SwiftUI

enum Activity: String, CaseIterable {
    case apps = "Apps", music = "Music", timer = "Timer", files = "Files", tools = "Tools"
    var symbol: String {
        switch self {
        case .apps: return "square.grid.2x2.fill"
        case .music: return "music.note"
        case .timer: return "timer"
        case .files: return "tray.fill"
        case .tools: return "square.grid.3x3"
        }
    }
    var color: Color {
        switch self {
        case .apps: return .white
        case .music: return .pink
        case .timer: return .orange
        case .files: return .cyan
        case .tools: return .mint
        }
    }
}

struct ActivityDeck: View {
    @ObservedObject var apps: AppControls
    @ObservedObject var media: NowPlaying
    @ObservedObject var timer: Countdown
    @ObservedObject var shelf: FileShelf
    @Binding var selection: Activity
    let visible: Bool
    @Namespace private var controls
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var active: Activity { shelf.targeted ? .files : selection }

    var body: some View {
        VStack(spacing: 13) {
            ZStack {
                switch active {
                case .apps: AppStrip(apps: apps)
                case .music: PlaybackStrip(media: media)
                case .timer: TimerStrip(timer: timer)
                case .tools: if visible { ToolDeck(media: media) }
                case .files:
                    VStack(spacing: 9) {
                        HStack {
                            Text("File Shelf").font(.system(size: 17, weight: .semibold))
                            Spacer()
                            if !shelf.files.isEmpty { Text("\(shelf.files.count)").foregroundStyle(.secondary) }
                        }
                        ShelfStrip(shelf: shelf)
                    }
                }
            }
            .frame(width: 336, height: 94)
            .id(active)
            .transition(reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            HStack(spacing: 2) {
                ForEach(Activity.allCases, id: \.self) { item in
                    let selected = active == item
                    Button { selection = item } label: {
                        HStack(spacing: 6) {
                            Image(systemName: item.symbol).frame(width: 17)
                            if selected { Text(item.rawValue).fixedSize() }
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(selected ? item.color : .white.opacity(0.65))
                        .frame(width: selected ? 92 : 44, height: 32)
                        .background {
                            if selected {
                                Capsule().fill(.white.opacity(0.14))

                                    .matchedGeometryEffect(id: "selection", in: controls)
                            }
                        }
                        .contentShape(Capsule())
                    }.buttonStyle(.plain).help(item.rawValue).accessibilityLabel(item.rawValue)
                     .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(3)
            .background(.white.opacity(0.075), in: Capsule())

        }
        .animation(reduced ? nil : .spring(response: 0.32, dampingFraction: 0.87), value: active)
        .onChange(of: shelf.files) { _ in selection = .files }
        .onChange(of: media.playing) { playing in
            if playing && timer.phase == .idle && !shelf.targeted && selection != .tools { selection = .music }
        }
        .onChange(of: timer.phase) { phase in
            if phase == .finished { selection = .timer }
        }
    }
}
