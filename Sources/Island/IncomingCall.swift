import AppKit

enum IncomingCall {
    static let sources: Set<String> = [
        "com.apple.FaceTime", "com.apple.mobilephone",
        "com.apple.facetime.NotificationService", "com.apple.facetime.NotificationViewBridgeService"
    ]

    private static let answers: Set<String> = [
        "accept", "answer", "answer call", "accept call", "fogadás", "elfogadás",
        "hívás fogadása", "felvétel", "válasz"
    ]
    private static let declines: Set<String> = [
        "decline", "decline call", "reject", "reject call", "elutasítás", "hívás elutasítása"
    ]
    private static let incoming: Set<String> = [
        "incoming call", "incoming audio call", "incoming video call", "incoming phone call",
        "incoming facetime call", "incoming facetime audio call", "incoming facetime video call",
        "bejövő hívás", "bejövő hanghívás", "bejövő videóhívás", "bejövő telefonhívás",
        "bejövő facetime-hívás", "bejövő facetime-audiohívás", "bejövő facetime-videóhívás"
    ]

    static func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: "‑", with: "-")
    }

    static func match(labels: [String], fields: [String:String], dedicated: Bool, hidden: Bool) -> IslandNotice? {
        let actions = Set(labels.map(normalize))
        let pair = !answers.isDisjoint(with: actions) && !declines.isDisjoint(with: actions)
        let descriptions = fields.values.map(normalize)
        let explicit = !hidden && !incoming.isDisjoint(with: descriptions)
        let signal = descriptions.contains { $0.contains("facetime") || $0.contains("call") || $0.contains("hívás") }
        let specific = !actions.isDisjoint(with: ["answer", "answer call", "accept call", "decline call",
                                                   "hívás fogadása", "hívás elutasítása", "fogadás"])
        guard explicit || (pair && (dedicated || signal || specific)) else { return nil }
        let name = hidden ? "" : fields["title"] ?? ""
        let generic = name.isEmpty || incoming.contains(normalize(name))
        return IslandNotice(title: generic ? "Incoming call" : name,
                            detail: generic ? "Answer on your Mac" : "Incoming call", isCall: true)
    }

    // Inspect only the controls of a transient banner or an Apple call panel.
    // Never invoke a button or infer a call from microphone activity alone.
    static func controls(_ root: AXUIElement) -> [String] {
        var labels = [String]()
        var remaining = 36
        func visit(_ element: AXUIElement, _ depth: Int) {
            guard remaining > 0, depth < 7 else { return }
            remaining -= 1
            if BannerReader.attribute(element, "AXHidden") as? Bool == true { return }
            let role = BannerReader.attribute(element, "AXRole") as? String
            if role == "AXButton" || role == "AXMenuButton" {
                for key in ["AXTitle","AXDescription","AXIdentifier"] {
                    if let text = BannerReader.attribute(element, key) as? String { labels.append(text) }
                }
                return
            }
            guard !["AXTable","AXList","AXOutline","AXTextField","AXStaticText","AXWebArea"].contains(role ?? "") else { return }
            var names: CFArray?
            if AXUIElementCopyActionNames(element, &names) == .success {
                for action in names as? [String] ?? [] where action.contains("Custom") {
                    var description: CFString?
                    if AXUIElementCopyActionDescription(element, action as CFString, &description) == .success,
                       let description { labels.append(description as String) }
                }
            }
            for child in (BannerReader.attribute(element, "AXChildren") as? [AXUIElement] ?? []).prefix(18) {
                visit(child, depth + 1)
            }
        }
        visit(root, 0)
        return labels
    }

    static func panels(pid: pid_t) -> [(String, IslandNotice)] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        var calls = [(String, IslandNotice)]()
        for window in (BannerReader.attribute(app, "AXWindows") as? [AXUIElement] ?? []).prefix(6) {
            guard BannerReader.attribute(window, "AXMinimized") as? Bool != true,
                  let notice = match(labels: controls(window), fields: [:], dedicated: true, hidden: true) else { continue }
            calls.append(("panel-\(pid)-\(CFHash(window))", notice))
        }
        return calls
    }
}
