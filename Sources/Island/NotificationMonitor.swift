import AppKit

// Only inspect transient banner groups. Never read widgets or the notification list.
enum BannerReader {
    static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var result: CFTypeRef?
        AXUIElementCopyAttributeValue(element, name as CFString, &result)
        return result
    }

    static func notice(_ fields: [String: String], privateMode: Bool) -> IslandNotice {
        guard !privateMode else { return IslandNotice(title: "New notification", detail: "") }
        return IslandNotice(title: fields["title"] ?? "New notification",
                            detail: fields["body"] ?? fields["subtitle"] ?? "")
    }

    static func scan(pid: pid_t, privateMode: Bool) -> [(String, IslandNotice)] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        var found: [(String, IslandNotice)] = []
        var budget = 70
        func children(_ e: AXUIElement) -> [AXUIElement] {
            attribute(e, "AXChildren") as? [AXUIElement] ?? []
        }
        func walk(_ e: AXUIElement, _ depth: Int) {
            guard depth < 8, budget > 0 else { return }
            budget -= 1
            let role = attribute(e, "AXSubrole") as? String ?? ""
            if role == "AXNotificationCenterBanner" || role == "AXNotificationCenterAlert" {
                guard (attribute(e, "AXHidden") as? Bool) != true else { return }
                let key = attribute(e, "AXIdentifier") as? String ?? String(CFHash(e))
                var fields = [String: String]()
                if !privateMode {
                    for item in children(e) {
                        guard let name = attribute(item, "AXIdentifier") as? String,
                              ["title", "subtitle", "body"].contains(name),
                              let text = attribute(item, "AXValue") as? String, !text.isEmpty else { continue }
                        fields[name] = String(text.prefix(220))
                    }
                }
                let call = IncomingCall.match(labels: IncomingCall.controls(e), fields: fields,
                                              dedicated: false, hidden: privateMode)
                if let call { found.append(("call-" + key, call)) }
                else if role == "AXNotificationCenterBanner" { found.append((key, notice(fields, privateMode: privateMode))) }
                return
            }
            guard !role.hasPrefix("AXNotificationCenter"),
                  ["AXWindow","AXGroup","AXScrollArea"].contains(attribute(e, "AXRole") as? String ?? ""),
                  !(attribute(e, "AXIdentifier") as? String ?? "").hasPrefix("widget-") else { return }
            for child in children(e).prefix(24) { walk(child, depth + 1) }
        }
        for window in attribute(app, "AXWindows") as? [AXUIElement] ?? [] {
            if attribute(window, "AXSubrole") as? String == "AXSystemDialog" { walk(window, 0) }
        }
        return found
    }
}

@MainActor
final class NotificationMonitor: NSObject {
    private static let bundle = "com.apple.notificationcenterui"
    private var observers: [pid_t: AXObserver] = [:]
    private var centerPID: pid_t?
    private var dirty = Set<pid_t>()
    private var ringing = [pid_t: Set<String>]()
    var callEnded: (() -> Void)?
    private var pending: DispatchWorkItem?
    private var generation = 0
    private var seen = [String]()
    private var busy = false
    private var retry = false
    private let worker = DispatchQueue(label: "Island.visibleBanners", qos: .userInitiated)
    var receive: ((IslandNotice) -> Void)?
    var connected: Bool { centerPID != nil }

    override init() {
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(launched), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(terminated), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(connect), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(connect), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        connect()
    }

    @objc private func launched(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let bundle = app.bundleIdentifier else { return }
        if bundle == Self.bundle { connect() }
        else if connected && IncomingCall.sources.contains(bundle) { observe(app.processIdentifier, center: false) }
    }

    @objc private func terminated(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        let pid = app.processIdentifier
        guard let observer = observers.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        if centerPID == pid { centerPID = nil }
        if ringing.removeValue(forKey: pid) != nil && ringing.isEmpty { callEnded?() }
    }

    @objc func connect() {
        generation += 1
        pending?.cancel()
        pending = nil
        dirty.removeAll()
        ringing.removeAll()
        for observer in observers.values {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observers.removeAll()
        centerPID = nil
        guard !UserDefaults.standard.bool(forKey: "DisableBanners"), AXIsProcessTrusted(),
              let pid = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundle).first?.processIdentifier else { return }
        observe(pid, center: true)
        for bundle in IncomingCall.sources {
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundle) {
                observe(app.processIdentifier, center: false)
            }
        }
    }

    private func observe(_ pid: pid_t, center: Bool) {
        guard observers[pid] == nil else { return }
        var result: AXObserver?
        let callback: AXObserverCallback = { source, _, _, context in
            guard let context else { return }
            MainActor.assumeIsolated {
                let monitor = Unmanaged<NotificationMonitor>.fromOpaque(context).takeUnretainedValue()
                if let pid = monitor.observers.first(where: { $0.value === source })?.key {
                    monitor.dirty.insert(pid)
                    monitor.schedule()
                }
            }
        }
        guard AXObserverCreate(pid, callback, &result) == .success, let result else { return }
        let app = AXUIElementCreateApplication(pid)
        var events = [kAXWindowCreatedNotification, kAXCreatedNotification, kAXUIElementDestroyedNotification]
        if center { events.append(kAXLayoutChangedNotification) }
        var registered = false
        for event in events {
            if AXObserverAddNotification(result, app, event as CFString, Unmanaged.passUnretained(self).toOpaque()) == .success {
                registered = true
            }
        }
        guard registered else { return }
        observers[pid] = result
        if center { centerPID = pid }
        else { dirty.insert(pid); schedule() }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(result), .commonModes)
    }

    private func schedule() {
        guard pending == nil else { return }
        let task = DispatchWorkItem { [weak self] in
            self?.pending = nil
            self?.scan()
        }
        pending = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: task)
    }

    private func scan() {
        if busy { retry = true; return }
        guard connected, AXIsProcessTrusted(), let pid = dirty.popFirst() else { return }
        guard observers[pid] != nil else { if !dirty.isEmpty { schedule() }; return }
        let center = pid == centerPID
        busy = true
        let token = generation
        let hidden = UserDefaults.standard.bool(forKey: "HideBannerText")
        worker.async { [weak self] in
            let items = center ? BannerReader.scan(pid: pid, privateMode: hidden) : IncomingCall.panels(pid: pid)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.busy = false
                if self.retry || !self.dirty.isEmpty { self.retry = false; self.schedule() }
                guard token == self.generation, self.observers[pid] != nil else { return }
                let previous = self.ringing[pid] ?? []
                let calls = Set(items.filter { $0.1.isCall }.map { $0.0 })
                self.ringing[pid] = calls.isEmpty ? nil : calls
                if !previous.isEmpty && self.ringing.isEmpty { self.callEnded?() }
                for (id, notice) in items {
                    if notice.isCall {
                        if !previous.contains(id) { self.receive?(notice) }
                        continue
                    }
                    guard !self.seen.contains(id) else { continue }
                    self.seen = Array((self.seen + [id]).suffix(64))
                    self.receive?(notice)
                }
            }
        }
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        for observer in observers.values { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes) }
    }
}
