import SwiftUI
import EventKit

@MainActor
final class Agenda: ObservableObject {
    static let shared = Agenda()
    private let store = EKEventStore()
    @Published var title = "See your next event"
    @Published var start: Date?
    @Published var join: URL?
    @Published var authorized = false
    @Published var denied = false
    private var observer: NSObjectProtocol?
    private var timer: Timer?
    init() {
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }
    func request() async {
        do {
            if #available(macOS 14, *) { _ = try await store.requestFullAccessToEvents() }
            else { _ = try await store.requestAccess(to: .event) }
            refresh()
        } catch { title = "Calendar access unavailable" }
    }
    static nonisolated func meetingURL(_ text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let hosts = ["meet.google.com","zoom.us","zoom.com","teams.microsoft.com","teams.live.com","webex.com","facetime.apple.com"]
        for match in detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? [] {
            guard let url = match.url, url.scheme == "https", let host = url.host?.lowercased() else { continue }
            if hosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return url }
        }
        return nil
    }
    func refresh() {
        timer?.invalidate()
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14, *) { authorized = status == .fullAccess }
        else { authorized = status == .authorized }
        denied = !authorized && status != .notDetermined
        start = nil
        join = nil
        guard authorized else { title = denied ? "Calendar access is off" : "See your next event"; return }
        let now = Date()
        let query = store.predicateForEvents(withStart: now, end: now.addingTimeInterval(604800), calendars: nil)
        let next = store.events(matching: query).filter { !$0.isAllDay && $0.status != .canceled && $0.endDate > now &&
            $0.attendees?.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) != true
        }.min { $0.startDate < $1.startDate }
        start = next?.startDate
        title = next?.title ?? "No timed events this week"
        if let next { join = Self.meetingURL([next.url?.absoluteString,next.location,next.notes].compactMap { $0 }.joined(separator:" ")) }
        timer = Timer.scheduledTimer(withTimeInterval: max(1,min(3600,next?.endDate.timeIntervalSinceNow ?? 3600)), repeats: false) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }
}
struct CalendarStrip: View {
    @ObservedObject var agenda = Agenda.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(agenda.title, systemImage: "calendar").font(.headline).lineLimit(1)
            if let date = agenda.start {
                HStack {
                    Text(date, format: .dateTime.weekday().hour().minute())
                    if date > Date() { Text(date, style: .timer).foregroundStyle(.secondary) }
                    else { Text("In progress").foregroundStyle(.green) }
                }.font(.caption)
            }
            if agenda.denied {
                Link("Open Calendar Privacy",destination: URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
            } else if !agenda.authorized {
                Button("Connect Calendar") { Task { await agenda.request() } }.buttonStyle(.bordered)
            } else if let url = agenda.join {
                Button("Join  ·  " + (url.host ?? "Meeting")) {
                    if NSWorkspace.shared.open(url) {
                        let host = url.host ?? ""
                        let meeting = Meeting.shared
                        if host == "meet.google.com" { meeting.client = .meet }
                        else if host.contains("teams.") { meeting.client = .teams }
                        else if host.contains("zoom.") { meeting.client = .zoom }
                        meeting.since = Date()
                    }
                }.lineLimit(1).buttonStyle(.borderedProminent)
            } else { Button("Open Calendar") { NSWorkspace.shared.open(URL(string:"calshow:")!) }.buttonStyle(.bordered) }
        }.onAppear { agenda.refresh() }
    }
}
