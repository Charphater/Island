import AppKit
import SwiftUI

struct ScreenLayout: Equatable {
    let screenFrame: CGRect
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let centerX: CGFloat

    let topWidth: CGFloat
    let barHeight: CGFloat

    @MainActor init(screen: NSScreen) {
        self.init(frame: screen.frame, topInset: screen.safeAreaInsets.top,
                  leftArea: screen.auxiliaryTopLeftArea, rightArea: screen.auxiliaryTopRightArea,
                  barHeight: screen.frame.maxY - screen.visibleFrame.maxY, width: UserDefaults.standard.object(forKey: "islandWidth") as? Double ?? 160)
    }

    init(frame: CGRect, topInset: CGFloat, leftArea: CGRect?, rightArea: CGRect?, barHeight: CGFloat = 30, width: CGFloat = 160) {
        self.barHeight = barHeight > 0 ? min(30, barHeight) : 22
        screenFrame = frame
        notchHeight = max(0, topInset)
        // Status items can move independently of their display.
        topWidth = min(240, max(140, width))
        centerX = frame.midX
        if topInset > 0, let left = leftArea, let right = rightArea {
            // Derive width from lengths, independent of the screen's origin.
            let gap = frame.width - left.width - right.width
            notchWidth = (60...360).contains(gap) ? gap : 180
        } else {
            notchWidth = topInset > 0 ? 180 : 0
        }
    }

    var hasNotch: Bool { notchHeight > 0 }
    var showsActivity = false
    var activityHeight: CGFloat { hasNotch ? (showsActivity ? 24 : 5) : barHeight }
    var collapsedSize: CGSize {
        CGSize(width: hasNotch ? notchWidth : topWidth, height: notchHeight + activityHeight)
    }
    var expandedSize: CGSize { CGSize(width: max(390, collapsedSize.width + 40), height: hasNotch ? notchHeight + 182 : 212) }
    var panelSize: CGSize { CGSize(width: expandedSize.width + 60, height: expandedSize.height + 40) }
    var panelFrame: CGRect {
        CGRect(x: centerX - panelSize.width / 2, y: screenFrame.maxY - panelSize.height,
               width: panelSize.width, height: panelSize.height)
    }
    func size(at progress: CGFloat) -> CGSize {
        CGSize(width: collapsedSize.width + (expandedSize.width - collapsedSize.width) * progress,
               height: collapsedSize.height + (expandedSize.height - collapsedSize.height) * progress)
    }
    func rect(at progress: CGFloat) -> CGRect {
        let size = size(at: progress)
        return CGRect(x: (panelSize.width - size.width) / 2, y: 0, width: size.width, height: size.height)
    }
    func shape(at progress: CGFloat) -> IslandOutline {
        IslandOutline(layout: self, progress: progress)
    }
    func contains(globalPoint: CGPoint, progress: CGFloat) -> Bool {
        let local = CGPoint(x: globalPoint.x - panelFrame.minX, y: globalPoint.y == panelFrame.maxY ? 0.01 : panelFrame.maxY - globalPoint.y)
        guard rect(at: progress).contains(local) else { return false }
        return shape(at: progress).path(in: rect(at: progress)).contains(local)
    }
}
