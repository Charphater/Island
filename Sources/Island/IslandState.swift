import AppKit
import SwiftUI

@MainActor
final class IslandState: ObservableObject {
    let shelf: FileShelf
    @Published var layout: ScreenLayout
    @Published private(set) var progress: CGFloat = 0
    private var target: CGFloat = 0
    private var motion = 1.0
    private var velocity: CGFloat = 0
    private var animationTimer: Timer?
    private var collapseTask: DispatchWorkItem?
    private var lastTick = ProcessInfo.processInfo.systemUptime
    var onFrame: (() -> Void)?

    init(layout: ScreenLayout, shelf: FileShelf? = nil) {
        self.layout = layout
        self.shelf = shelf ?? FileShelf()
    }

    @Published private(set) var battery: Battery?
    @Published private(set) var notice: IslandNotice?
    private var dismissal: DispatchWorkItem?

    func show(_ reading: Battery) {
        guard notice?.isCall != true else { return }
        notice = nil
        battery = reading
        present(progress: 0.53, seconds: 3.5)
    }

    func notify(_ message: IslandNotice, preview: Bool = false) {
        guard preview || (!shelf.targeted && target < 1 && (message.isCall || (battery == nil && notice?.isCall != true))) else { return }
        battery = nil
        notice = message
        present(progress: 0.66, seconds: message.isCall ? 8 : 4)
    }

    func dismissNotice() {
        guard notice != nil else { return }
        finishBanner()
    }

    private func finishBanner() {
        dismissal?.cancel()
        dismissal = nil
        battery = nil
        notice = nil
        let inside = layout.contains(globalPoint: NSEvent.mouseLocation, progress: progress)
        animate(to: inside || shelf.targeted ? 1 : 0)
    }

    private func present(progress: CGFloat, seconds: Double) {
        collapseTask?.cancel()
        collapseTask = nil
        dismissal?.cancel()
        animate(to: progress)
        let task = DispatchWorkItem { [weak self] in self?.finishBanner() }
        dismissal = task
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: task)
    }

    func hover(_ inside: Bool) {
        if shelf.targeted { dismissNotice() }
        guard battery == nil, notice == nil else { return }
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
        motion = min(1.25, max(0.75, UserDefaults.standard.object(forKey: "motionSpeed") as? Double ?? 1))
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
        let dt = CGFloat(min((now - lastTick) * motion, 1 / 30))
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
