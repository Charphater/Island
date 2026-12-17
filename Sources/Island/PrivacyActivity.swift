import AVFoundation
import CoreAudio
import Combine

// Observe device use without opening a capture session or reading samples.
@MainActor
final class PrivacyActivity: ObservableObject {
    @Published private(set) var camera = false
    @Published private(set) var microphone = false
    private var cameras: [AVCaptureDevice] = []
    private var observations: [NSKeyValueObservation] = []
    private var connections = Set<AnyCancellable>()
    private let audio = InputMonitor()

    init() {
        for name in [AVCaptureDevice.wasConnectedNotification, AVCaptureDevice.wasDisconnectedNotification] {
            NotificationCenter.default.publisher(for: name).receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.watchCameras() }.store(in: &connections)
        }
        watchCameras()
        audio.start { [weak self] value in
            if self?.microphone != value { self?.microphone = value }
        }
    }

    private func watchCameras() {
        var types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera]
        if #available(macOS 14, *) { types += [.external, .continuityCamera] }
        else { types.append(.externalUnknown) }
        cameras = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .unspecified).devices
        observations = cameras.map { device in
            device.observe(\.isInUseByAnotherApplication, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async { self?.updateCamera() }
            }
        }
        updateCamera()
    }

    private func updateCamera() {
        camera = cameras.contains { $0.isInUseByAnotherApplication }
    }

}
