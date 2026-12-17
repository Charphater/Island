import AppKit

// The status button owns the menu row. The panel owns the expanded area.
final class ShelfDropTarget: NSView {
    private let state: IslandState
    init(state: IslandState, frame: NSRect) {
        self.state = state
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { nil }

    override func mouseDown(with event: NSEvent) { superview?.mouseDown(with: event) }
    override func rightMouseDown(with event: NSEvent) { superview?.rightMouseDown(with: event) }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let window else { return [] }
        let point = window.convertPoint(toScreen: sender.draggingLocation)
        let inside = state.layout.contains(globalPoint: point, progress: state.progress)
        let accept = inside && sender.draggingSourceOperationMask.contains(.copy)
        if state.shelf.targeted != accept { state.shelf.targeted = accept }
        if accept { state.hover(true) }
        return accept ? .copy : []
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { endDrop() }
    override func draggingEnded(_ sender: NSDraggingInfo) { endDrop() }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { endDrop() }
        return draggingUpdated(sender) == .copy && state.shelf.accept(sender.draggingPasteboard)
    }
    private func endDrop() {
        state.shelf.targeted = false
        state.onFrame?()
    }
}
