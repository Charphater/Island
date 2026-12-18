import SwiftUI

struct IslandView: View {
    @ObservedObject var state: IslandState

    @AppStorage("tint") private var tint = true
    @State private var selection: Activity = .apps
    @ObservedObject var countdown: Countdown
    @StateObject private var apps = AppControls()
    @ObservedObject var privacy: PrivacyActivity
    @ObservedObject var media: NowPlaying
    @ObservedObject private var download = Transfer.shared

    private var needsRow: Bool {
        state.layout.hasNotch && (media.playing || privacy.camera || privacy.microphone ||
                                 countdown.phase != .idle || download.task != nil)
    }

    private func updateRow() {
        guard state.layout.showsActivity != needsRow else { return }
        state.layout.showsActivity = needsRow
        state.onFrame?()
    }

    var body: some View {
        let layout = state.layout
        let progress = state.progress
        let size = layout.size(at: progress)
        ZStack(alignment: .top) {
            Color.clear
            layout.shape(at: progress).fill(.black)
                .frame(width: size.width, height: size.height)
                .overlay {
                    RadialGradient(colors: [selection.color.opacity(selection == .apps ? 0.075 : 0.16), .clear],
                                   center: UnitPoint(x: 0.13, y: 0.27), startRadius: 2, endRadius: 205)
                        .padding(.top, layout.hasNotch ? layout.notchHeight : 0)
                        .opacity(tint ? Double(max(0, min(1, progress))) : 0)
                }
                .overlay(alignment: .top) {
                    collapsed.opacity(layout.hasNotch ? Double(max(0, 1 - progress * 3)) : 1)
                }
                .overlay(alignment: .top) {
                if let notice = state.notice {
                    NotificationBanner(notice: notice, dismiss: state.dismissNotice)
                        .padding(.top, (layout.hasNotch ? layout.notchHeight : layout.barHeight) + 25)
                        .opacity(Double(max(0, min(1, (progress - 0.4) / 0.23))))
                } else if let battery = state.battery {
                    BatteryBanner(battery: battery)
                        .padding(.top, (layout.hasNotch ? layout.notchHeight : layout.barHeight) + 35)
                        .opacity(Double(max(0, min(1, (progress - 0.36) / 0.23))))
                } else {
                ActivityDeck(apps: apps, media: media, timer: countdown, shelf: state.shelf, selection: $selection, visible: progress > 0.35)
                .environment(\.colorScheme, .dark)
                .allowsHitTesting(progress > 0.9)
                .padding(.horizontal, 24)
                .padding(.top, layout.hasNotch ? layout.notchHeight + 17 : layout.barHeight + 17)
                .frame(width: layout.expandedSize.width)
                .opacity(Double(max(0, min(1, (progress - 0.35) / 0.65))))
                }
            }
            .clipShape(layout.shape(at: progress))
            .overlay {
                layout.shape(at: progress).stroke(.white.opacity(0.13 * Double(max(0, progress))), lineWidth: 0.7)
                    .mask(alignment: .bottom) {
                        Rectangle().padding(.top, layout.hasNotch ? layout.notchHeight + 1 : 1)
                    }
                    .allowsHitTesting(false)
            }
        }
        .frame(width: layout.panelSize.width, height: layout.panelSize.height, alignment: .top)
        .ignoresSafeArea()
        .foregroundStyle(.white)
        .onAppear {
            updateRow()
            countdown.onFinish = { NSSound(named: "Glass")?.play() }
        }
        .onChange(of: needsRow) { _ in updateRow() }
        .onChange(of: progress > 0.8) { open in
            if open && selection != .tools {
                if countdown.phase != .idle { selection = .timer }
                else if media.playing { selection = .music }
            }
            apps.readTitle(open && selection == .apps)
        }
        .onChange(of: selection) { apps.readTitle(progress > 0.8 && $0 == .apps) }

    }

    private var collapsed: some View {
        PillActivity(layout: state.layout, camera: privacy.camera, microphone: privacy.microphone,
                     player: media.playing ? media.player : nil, cover: media.cover, timer: countdown)
    }
}
