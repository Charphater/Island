import IOKit.ps
import Foundation

struct Battery: Equatable {
    let percent: Int
    let plugged: Bool
    let charging: Bool

    static func read() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for item in list {
            guard let data = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String: Any],
                  data[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let value = data[kIOPSCurrentCapacityKey] as? Int,
                  let max = data[kIOPSMaxCapacityKey] as? Int, max > 0, (0...max).contains(value),
                  let source = data[kIOPSPowerSourceStateKey] as? String else { continue }
            return Battery(percent: value * 100 / max, plugged: source == kIOPSACPowerValue,
                           charging: data[kIOPSIsChargingKey] as? Bool ?? false)
        }
        return nil
    }

    var label: String {
        if !plugged { return "Low Battery" }
        if percent == 100 { return "Fully Charged" }
        return charging ? "Charging" : "Power Connected"
    }

    func shouldShow(after old: Battery?) -> Bool {
        if plugged { return old?.plugged == false || (charging && old?.charging == false) }
        return [20, 10, 5].contains { percent <= $0 && (old == nil || old?.plugged == true || (old?.percent ?? 0) > $0) }
    }
}

@MainActor
final class BatteryMonitor {
    private var previous: Battery?
    private var source: CFRunLoopSource?
    private let notify: (Battery) -> Void

    init(notify: @escaping (Battery) -> Void) {
        self.notify = notify
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue().refresh()
            }
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
        refresh()
    }

    private func refresh() {
        guard let next = Battery.read() else { return }
        if next.shouldShow(after: previous) { notify(next) }
        previous = next
    }

    deinit { if let source { CFRunLoopSourceInvalidate(source) } }
}
