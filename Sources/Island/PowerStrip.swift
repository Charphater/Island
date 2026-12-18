import SwiftUI
import IOKit.ps

struct PowerStrip: View {
    static func estimate() -> String {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return "No battery" }
        for item in list {
            guard let data = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String:Any],
                  data[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            let charging = data[kIOPSIsChargingKey] as? Bool == true
            if !charging && data[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue { return "On external power" }
            guard let minutes = data[charging ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int, minutes > 0 else { return "Estimating time…" }
            return "\(minutes/60)h \(minutes%60)m " + (charging ? "until full" : "remaining")
        }
        return "No internal battery"
    }
    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            VStack(alignment: .leading, spacing: 9) {
                if let battery = Battery.read() {
                    Label("Mac  ·  \(battery.percent)%", systemImage: battery.charging ? "bolt.fill" : "battery.75")
                        .font(.headline)
                    ProgressView(value: Double(battery.percent), total: 100).tint(battery.percent < 21 ? .orange : .green)
                }
                Text(Self.estimate()).foregroundStyle(.secondary)
            }
        }
    }
}
