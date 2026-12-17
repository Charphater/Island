import AppKit
import SwiftUI

@MainActor
final class IslandState: ObservableObject {
    let shelf = FileShelf()
    @Published var layout: ScreenLayout
    @Published private(set) var progress: CGFloat = 0
    private var target: CGFloat = 0
    private var velocity: CGFloat = 0
    private var animationTimer: Timer?
    private var collapseTask: DispatchWorkItem?
    private var lastTick = ProcessInfo.processInfo.systemUptime
    var onFrame: (() -> Void)?

    init(layout: ScreenLayout) { self.layout = layout }

    @Published private(set) var battery: Battery?
    private var dismissal: DispatchWorkItem?

    func show(_ reading: Battery) {
        collapseTask?.cancel()
        collapseTask = nil
        dismissal?.cancel()
        battery = reading
        animate(to: 0.53)
        let task = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.battery = nil
            let inside = self.layout.contains(globalPoint: NSEvent.mouseLocation, progress: self.progress)
            self.animate(to: inside ? 1 : 0)
        }
        dismissal = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: task)
    }

    func hover(_ inside: Bool) {
        guard battery == nil else { return }
        if inside {
            collapseTask?.cancel()
            collapseTask = nil
            animate(to: 1)
        } else if collapseTask == nil, target != 0 {
            let task = DispatchWorkItem { [weak self] in
                self?.collapseTask = nil
                self?.animate(to: 0)
            }
            collapseTask = task
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: task)
        }
    }

    private func animate(to value: CGFloat) {
        guard target != value else { return }
        target = value
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            animationTimer?.invalidate()
            animationTimer = nil
            progress = value
            onFrame?()
            return
        }
        guard animationTimer == nil else { return }
        lastTick = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        animationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = CGFloat(min(now - lastTick, 1 / 30))
        lastTick = now
        // Damped spring; the view and pointer hit region share the same live geometry.
        velocity += ((target - progress) * 230 - velocity * 24) * dt
        progress += velocity * dt
        if abs(progress - target) < 0.001 && abs(velocity) < 0.01 {
            progress = target
            velocity = 0
            animationTimer?.invalidate()
            animationTimer = nil
        }
        onFrame?()
    }
}
