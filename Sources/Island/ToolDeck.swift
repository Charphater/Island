import SwiftUI

enum IslandTool: String, CaseIterable {
    case power = "Power"
    case pods = "AirPods"
    case levels = "Levels"
    case agenda = "Calendar"
    case meeting = "Meeting"
    case downloads = "Downloads"
    case clipboard = "Clipboard"
    case system = "System"
    case focus = "Focus"
    case launch = "Launch"
    case lyrics = "Lyrics"
    case phone = "iPhone"
    var icon: String {
        switch self {
        case .power: return "battery.75"
        case .pods: return "airpodspro"
        case .levels: return "slider.horizontal.3"
        case .agenda: return "calendar"
        case .meeting: return "video"
        case .downloads: return "arrow.down.circle"
        case .clipboard: return "doc.on.clipboard"
        case .system: return "gauge"
        case .focus: return "moon"
        case .launch: return "pin"
        case .lyrics: return "music.mic"
        case .phone: return "iphone"
        }
    }
}

struct ToolDeck: View {
    @ObservedObject var media: NowPlaying
    @State private var selected: IslandTool?
    var body: some View {
        if let selected {
            HStack(spacing: 10) {
                Button { self.selected = nil } label: {
                    Image(systemName: "chevron.left").frame(width: 26, height: 42)
                        .background(.white.opacity(0.10), in: Capsule())
                }.help("All tools")
                Group {
                    switch selected {
                    case .power: PowerStrip()
                    case .pods: HeadphoneStrip()
                    case .levels: LevelStrip()
                    case .agenda: CalendarStrip()
                    case .meeting: MeetingStrip()
                    case .downloads: DownloadStrip()
                    case .clipboard: ClipboardStrip()
                    case .system: SystemStrip()
                    case .focus: FocusStrip()
                    case .launch: LauncherStrip()
                    case .lyrics: LyricsStrip(media: media)
                    case .phone: PhoneStrip()
                    }
                }.frame(width: 300, height: 94)
            }.buttonStyle(.plain)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: [.init(.fixed(43)), .init(.fixed(43))], spacing: 5) {
                    ForEach(IslandTool.allCases, id: \.self) { tool in
                        Button { selected = tool } label: {
                            VStack(spacing: 3) {
                                Image(systemName: tool.icon).font(.system(size: 15, weight: .medium))
                                Text(tool.rawValue).font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
                            }.frame(width: 51, height: 43)
                            .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain).help(tool.rawValue)
                    }
                }.frame(height: 94)
            }
        }
    }
}
