import CoreAudio
import AppKit

@available(macOS 14.2, *)
final class PlayerTap {
    private var tap: AudioObjectID = 0
    private var device: AudioObjectID = 0
    private var proc: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "Island.Meter", qos: .userInitiated)

    private static func process(_ pid: pid_t) -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        var pid = pid
        var id: AudioObjectID = 0
        var size: UInt32 = 4
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 4, &pid, &size, &id) == noErr,
              id != 0 else { return nil }
        return id
    }

    init?(player: Player, publish: @escaping ([Float]) -> Void) {
        let ids = NSRunningApplication.runningApplications(withBundleIdentifier: player.id)
            .compactMap { Self.process($0.processIdentifier) }
        guard !ids.isEmpty else { return nil }
        let description = CATapDescription(monoMixdownOfProcesses: ids)
        description.name = "Island Music"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        guard AudioHardwareCreateProcessTap(description, &tap) == noErr else { return nil }
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout.size(ofValue: format))
        var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        guard AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &format) == noErr,
              format.mSampleRate > 0, format.mChannelsPerFrame == 1, format.mBitsPerChannel == 32,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0 else { return nil }
        let config: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Island Levels",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString,
                                             kAudioSubTapDriftCompensationKey: true]]
        ]
        guard AudioHardwareCreateAggregateDevice(config as CFDictionary, &device) == noErr else { return nil }
        let meter = BandMeter(rate: format.mSampleRate)
        let result = AudioDeviceCreateIOProcIDWithBlock(&proc, device, queue) { _, input, _, _, _ in
            let buffer = input.pointee.mBuffers
            guard let raw = buffer.mData, buffer.mDataByteSize > 0 else { return }
            let samples = UnsafeBufferPointer(start: raw.assumingMemoryBound(to: Float.self), count: Int(buffer.mDataByteSize)/4)
            if let levels = meter.measure(samples) { publish(levels) }
        }
        guard result == noErr, let proc, AudioDeviceStart(device, proc) == noErr else { return nil }
    }
    deinit {
        if let proc {
            AudioDeviceStop(device, proc)
            AudioDeviceDestroyIOProcID(device, proc)
        }
        if device != 0 { AudioHardwareDestroyAggregateDevice(device) }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }
    }
}
