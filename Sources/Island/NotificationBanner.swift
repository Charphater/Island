import SwiftUI

struct IslandNotice: Equatable {
    let title: String
    let detail: String
    var isCall = false
    var symbol = "bell.badge.fill"
    var level: Double? = nil
    static let preview = IslandNotice(title: "Island", detail: "Notifications appear here.")
}

struct NotificationBanner: View {
    let notice: IslandNotice
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: notice.isCall ? "phone.fill" : notice.symbol)
                .font(.system(size: 17)).symbolRenderingMode(.hierarchical)
                .frame(width: 34, height: 34).background(notice.isCall ? Color.green : Color.white.opacity(0.13), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: notice.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                if let level = notice.level { ProgressView(value: level).tint(.white).animation(.easeOut(duration: 0.14), value: level) }
                if !notice.detail.isEmpty {
                    Text(verbatim: notice.detail).font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.75)).lineLimit(2)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                    .frame(width: 24, height: 24).background(.white.opacity(0.12), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Dismiss from Island")
        }.frame(width: 264, height: 58)
    }
}
