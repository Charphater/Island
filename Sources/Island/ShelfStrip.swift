import SwiftUI

struct ShelfStrip: View {
    @ObservedObject var shelf: FileShelf

    var body: some View {
        Group {
            if shelf.files.isEmpty || shelf.targeted {
                Label(shelf.targeted ? "Release to add files" : "Drop files here", systemImage: "tray.and.arrow.down.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(shelf.targeted ? Color.mint : .white.opacity(0.72))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(shelf.targeted ? Color.mint.opacity(0.15) : Color.white.opacity(0.075),
                                in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(shelf.targeted ? Color.mint : .white.opacity(0.08), lineWidth: 0.7))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(shelf.files, id: \.self) { url in
                            ZStack(alignment: .topTrailing) {
                                ShelfDragItem(url: url)
                                    .frame(width: 103, height: 56)
                                    .help(url.path)
                                Button { shelf.remove(url) } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary).frame(width: 22,height: 22)
                                }.buttonStyle(.plain).help("Remove from shelf").accessibilityLabel("Remove " + url.lastPathComponent + " from shelf")
                            }.background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }
        }.frame(height: 56)
    }
}

// Advertise a native file URL and permit only copies to external destinations.
private struct ShelfDragItem: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> FileTile { FileTile(frame: .zero) }
    func updateNSView(_ view: FileTile, context: Context) { view.file = url }
}

final class FileTile: NSView, NSDraggingSource {
    var file: URL? {
        didSet {
            guard file != oldValue, let file else { return }
            icon = NSWorkspace.shared.icon(forFile: file.path)
            setAccessibilityLabel(file.lastPathComponent)
            needsDisplay = true
        }
    }
    private var icon: NSImage?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let file else { return }
        icon?.draw(in: CGRect(x: bounds.midX - 14,y: 22,width: 28,height: 28))
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingMiddle
        (file.lastPathComponent as NSString).draw(in: CGRect(x: 4,y: 4,width: bounds.width-8,height: 15),
            withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.white, .paragraphStyle: style])
    }
    override func mouseDown(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {
        guard let file, let icon else { return }
        guard FileManager.default.fileExists(atPath: file.path) else { NSSound.beep(); return }
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(CGRect(x: bounds.midX - 16, y: 20, width: 32, height: 32), contents: icon)
        beginDraggingSession(with: [item], event: event, source: self)
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }
}
