import AppKit

@main struct ShelfTests {
    @MainActor static func main() throws {
        let suite = "IslandShelfTests." + UUID().uuidString
        let store = UserDefaults(suiteName: suite)!
        let board = NSPasteboard.withUniqueName()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        defer {
            board.releaseGlobally()
            store.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: dir)
        }
        let urls = ["Café draft.txt", "Notes.txt"].map { dir.appendingPathComponent($0) }
        for file in urls { try "original".write(to: file, atomically: true, encoding: .utf8) }
        let shelf = FileShelf(defaults: store)
        board.setString("ordinary text", forType: .string)
        precondition(!shelf.accept(board))
        board.clearContents()
        precondition(board.writeObjects(urls.map { $0 as NSURL }))
        precondition(shelf.accept(board) && shelf.accept(board))
        precondition(shelf.files.count == 2)
        let restored = FileShelf(defaults: store)
        precondition(restored.files == shelf.files)
        restored.remove(restored.files[0])
        precondition(FileShelf(defaults: store).files.count == 1)
        for file in urls {
            let contents = try String(contentsOf: file, encoding: .utf8)
            precondition(contents == "original")
        }
        print("PASS: file pasteboard, multiple items, duplicates, persistence and safe removal")
    }
}
