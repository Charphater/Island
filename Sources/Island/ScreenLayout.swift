import AppKit
import SwiftUI

struct ScreenLayout: Equatable {
    let screenFrame: CGRect
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let centerX: CGFloat

    let topWidth: CGFloat
    let barHeight: CGFloat

    @MainActor init(screen: NSScreen, slot: CGRect?) {
        self.init(frame: screen.frame, topInset: screen.safeAreaInsets.top,
                  leftArea: screen.auxiliaryTopLeftArea, rightArea: screen.auxiliaryTopRightArea,
                  barHeight: screen.frame.maxY - screen.visibleFrame.maxY, slot: slot)
    }

    init(frame: CGRect, topInset: CGFloat, leftArea: CGRect?, rightArea: CGRect?, barHeight: CGFloat = 30, slot: CGRect? = nil) {
        self.barHeight = barHeight > 0 ? min(30, barHeight) : 22
        screenFrame = frame
        notchHeight = max(0, topInset)
        let usable = slot.flatMap { area -> CGRect? in
            guard area.width >= 96, area.intersects(frame), area.maxX > frame.minX + frame.width / 4,
                  abs(area.maxY - frame.maxY) < 2 else { return nil }
            return area
        }
        topWidth = min(160, usable?.width ?? 160)
        if topInset > 0, let left = leftArea, let right = rightArea {
            notchWidth = max(0, right.minX - left.maxX)
            centerX = (left.maxX + right.minX) / 2
        } else {
            notchWidth = topInset > 0 ? 180 : 0
            if topInset == 0, let slot = usable {
                let margin = topWidth / 2
                centerX = min(max(frame.midX, slot.minX + margin), slot.maxX - margin)
            } else {
                centerX = frame.midX
            }
        }
    }

    var hasNotch: Bool { notchHeight > 0 }
    var collapsedSize: CGSize {
        CGSize(width: hasNotch ? notchWidth + 100 : topWidth, height: hasNotch ? notchHeight + 8 : barHeight)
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
    func inStatusRow(_ point: CGPoint) -> Bool {
        !hasNotch && point.y >= screenFrame.maxY - barHeight
    }

    func contains(globalPoint: CGPoint, progress: CGFloat) -> Bool {
        let local = CGPoint(x: globalPoint.x - panelFrame.minX, y: globalPoint.y == panelFrame.maxY ? 0.01 : panelFrame.maxY - globalPoint.y)
        guard rect(at: progress).contains(local) else { return false }
        return shape(at: progress).path(in: rect(at: progress)).contains(local)
    }
}
