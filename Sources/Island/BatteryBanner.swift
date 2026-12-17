import SwiftUI

struct BatteryBanner: View {
    let battery: Battery
    private var color: Color { battery.plugged ? .green : battery.percent <= 10 ? .red : .orange }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: battery.plugged ? (battery.charging ? "bolt.fill" : "powerplug.fill") : "battery.25")
                    .foregroundStyle(color)
                Text(battery.label).font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 4)
                Text("\(battery.percent)%").font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
            }.lineLimit(1).minimumScaleFactor(0.8)
            GeometryReader { rect in
                Capsule().fill(.white.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule().fill(color).frame(width: rect.size.width * CGFloat(battery.percent) / 100)
                    }
            }.frame(height: 5)
        }
        .frame(width: 214)
        .accessibilityElement(children: .combine)
    }
}
