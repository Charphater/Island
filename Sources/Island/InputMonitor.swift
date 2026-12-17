import CoreAudio
import Foundation

// A single monitor lives for the app's lifetime. Core Audio must get the
// identical C callback when removing a subscription. Never rebuild inside it.
private let changes = DispatchSource.makeUserDataAddSource(queue: .main)
private func inputChanged(_ id: AudioObjectID, _ count: UInt32,
                          _ properties: UnsafePointer<AudioObjectPropertyAddress>,
                          _ context: UnsafeMutableRawPointer?) -> OSStatus {
    changes.add(data: 1)
    return noErr
}

final class InputMonitor {
    private struct Watch: Hashable {
        let id: AudioObjectID
        let key: UInt32
        init(_ id: AudioObjectID, _ key: UInt32) { self.id = id; self.key = key }

        func install(_ enabled: Bool) -> Bool {
            var property = AudioObjectPropertyAddress(mSelector: key,
                mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            if enabled {
                return AudioObjectHasProperty(id, &property) &&
                    AudioObjectAddPropertyListener(id, &property, inputChanged, nil) == noErr
            }
            return AudioObjectRemovePropertyListener(id, &property, inputChanged, nil) == noErr
        }
    }

    private var active = Set<Watch>()
    private var scheduled = false
    private var dirty = false
    private let queue = DispatchQueue(label: "Island.InputMonitor", qos: .utility)
    private static let resumeOnce: Void = changes.resume()

    func start(_ report: @escaping @MainActor (Bool) -> Void) {
        changes.setEventHandler { [weak self] in
            guard let self else { return }
            if self.scheduled { self.dirty = true; return }
            self.scheduled = true
            self.queue.asyncAfter(deadline: .now() + 0.15) {
                let value = self.refresh()
                DispatchQueue.main.async {
                    self.scheduled = false
                    if self.dirty {
                        self.dirty = false
                        changes.add(data: 1)
                    }
                    report(value)
                }
            }
        }
        _ = Self.resumeOnce
        changes.add(data: 1)
    }

    private func refresh() -> Bool {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var desired: Set<Watch> = [Watch(system, kAudioHardwarePropertyDevices)]
        var running = false
        for id in values(system, kAudioHardwarePropertyDevices) {
            guard !values(id, kAudioDevicePropertyStreams, kAudioDevicePropertyScopeInput).isEmpty,
                  values(id, kAudioDevicePropertyTransportType).first != kAudioDeviceTransportTypeVirtual else { continue }
            desired.insert(Watch(id, kAudioDevicePropertyDeviceIsRunningSomewhere))
            if values(id, kAudioDevicePropertyDeviceIsRunningSomewhere).first == 1 { running = true }
        }
        // Only a running input-capable device needs an input vs output check.
        if running, #available(macOS 14.2, *) {
            desired.insert(Watch(system, kAudioHardwarePropertyProcessObjectList))
            let processes = values(system, kAudioHardwarePropertyProcessObjectList)
            for id in processes { desired.insert(Watch(id, kAudioProcessPropertyIsRunningInput)) }
            running = processes.contains { values($0, kAudioProcessPropertyIsRunningInput).first == 1 }
        }
        for watch in active.subtracting(desired) {
            _ = watch.install(false)
            active.remove(watch)
        }
        for watch in desired.subtracting(active) where watch.install(true) { active.insert(watch) }
        return running
    }

    deinit { for watch in active { _ = watch.install(false) } }

    private func address(_ key: UInt32, _ scope: UInt32 = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        .init(mSelector: key, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private func values(_ id: AudioObjectID, _ key: UInt32, _ scope: UInt32 = kAudioObjectPropertyScopeGlobal) -> [UInt32] {
        var property = address(key, scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &property, 0, nil, &size) == noErr, size >= 4 else { return [] }
        var result = [UInt32](repeating: 0, count: Int(size) / 4)
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &result) == noErr else { return [] }
        return Array(result.prefix(Int(size) / 4))
    }

}
