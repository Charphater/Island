import AppKit
import Security
import SwiftUI

enum UpdatePreferences {
    static func register(in defaults: UserDefaults = .standard) {
        // Registration only supplies missing values. Saved choices take precedence.
        defaults.register(defaults: ["autoCheck": true, "installUpdates": true])
    }

    static func automaticInstall(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: "autoCheck") && defaults.bool(forKey: "installUpdates")
    }
}

struct Release: Decodable {
    let tag_name: String
    struct Asset: Decodable { let name: String; let browser_download_url: URL }
    let assets: [Asset]
    static func version(_ text: String) -> [Int]? {
        let parts = (text.hasPrefix("v") ? text.dropFirst() : text[...]).split(separator: ".", omittingEmptySubsequences: false)
        let values = parts.compactMap { Int($0) }
        return values.count == 3 && parts.count == 3 && values.allSatisfy { $0 >= 0 } ? values : nil
    }
    var download: URL? {
        guard let url = assets.first(where: { $0.name == "Island.dmg" })?.browser_download_url,
              url.absoluteString == "https://github.com/Charphater/Island/releases/download/\(tag_name)/Island.dmg"
        else { return nil }
        return url
    }
}

@MainActor
final class Updates: ObservableObject {
    static let shared = Updates()
    @Published var status = "Checks GitHub releases for Island."
    @Published var available: Release?
    @Published var busy = false
    private var timer: Timer?
    var waitForCountdown: (() async -> Void)?

    static func launchReplacement(at target: URL) async throws {
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        options.createsNewApplicationInstance = true
        options.promptsUserIfNeeded = false
        let replacement = try await NSWorkspace.shared.openApplication(at: target, configuration: options)
        guard replacement.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !replacement.isTerminated else { throw Installer.Failure() }
    }
    func schedule() {
        timer?.invalidate()
        guard UserDefaults.standard.bool(forKey: "autoCheck") else { return }
        check()
        timer = Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.check() }
        }
    }
    func check() {
        guard !busy else { return }
        busy = true
        status = "Checking…"
        Task {
            defer { busy = false }
            do {
                let (data, response) = try await URLSession.shared.data(from: URL(string: "https://api.github.com/repos/Charphater/Island/releases/latest")!)
                if (response as? HTTPURLResponse)?.statusCode == 404 {
                    available = nil
                    status = "No published release yet."
                    return
                }
                let release = try JSONDecoder().decode(Release.self, from: data)
                guard let next = Release.version(release.tag_name),
                      let current = Release.version(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") else { throw URLError(.cannotParseResponse) }
                available = current.lexicographicallyPrecedes(next) ? release : nil
                status = available == nil ? "Up to date" : "Island \(release.tag_name) available"
                if available != nil {
                    if UpdatePreferences.automaticInstall(), available?.download != nil {
                        Task { @MainActor in self.install(automatic: true) }
                    } else { NotificationCenter.default.post(name: .init("IslandUpdateReady"), object: nil) }
                }
            } catch { status = "Couldn’t check GitHub. Try again later." }
        }
    }
    func install(automatic: Bool = false) {
        guard !automatic || UpdatePreferences.automaticInstall() else { return }
        guard !busy, let release = available, let url = release.download else { return }
        busy = true
        status = "Downloading and verifying…"
        let target = Bundle.main.bundleURL
        Task {
            defer { busy = false }
            do {
                let (image, response) = try await URLSession.shared.download(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                guard !automatic || UpdatePreferences.automaticInstall() else {
                    status = "Automatic installation canceled."
                    return
                }
                try await Task.detached { try Installer.replace(target, with: image, version: release.tag_name) }.value
                available = nil
                status = "Installed. Waiting for any active timer before restarting…"
                await waitForCountdown?()
                status = "Restarting Island…"
                do {
                    try await Self.launchReplacement(at: target)
                    NSApp.terminate(nil)
                } catch {
                    status = "Installed. Automatic restart failed. Quit and reopen Island."
                    NotificationCenter.default.post(name: .init("IslandUpdateReady"), object: nil)
                }
            } catch { status = error.localizedDescription }
        }
    }
}

enum Installer {
    struct Failure: LocalizedError {
        var errorDescription: String? { "Update refused. Install a matching signed release in Applications." }
    }
    static func signature(_ app: URL) throws -> Data {
        var code: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == 0, let code,
              SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate), nil) == 0,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == 0,
              let certs = (info as? [String:Any])?[kSecCodeInfoCertificates as String] as? [SecCertificate],
              let leaf = certs.first else { throw Failure() }
        return SecCertificateCopyData(leaf) as Data
    }
    static func disk(_ args: [String]) throws {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
        task.arguments = args
        task.standardInput = FileHandle.nullDevice
        try task.run()
        task.waitUntilExit()
        if task.terminationStatus != 0 { throw Failure() }
    }
    static func replace(_ app: URL, with image: URL, version: String) throws {
        let fm = FileManager.default
        guard app.path == "/Applications/Island.app" || app.path == fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Island.app").path else { throw Failure() }
        let identity = try signature(app)
        let stage = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? fm.removeItem(at: stage) }
        let mount = stage.appendingPathComponent("volume")
        try disk(["attach","-readonly","-nobrowse","-noautoopen","-mountpoint",mount.path,image.path])
        defer { try? disk(["detach", mount.path]) }
        let src = mount.appendingPathComponent("Island.app")
        let copy = stage.appendingPathComponent("Island.app")
        guard try src.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else { throw Failure() }
        try fm.copyItem(at: src, to: copy)
        guard try signature(copy) == identity, let bundle = Bundle(url: copy),
              bundle.bundleIdentifier == "local.island.mac",
              let number = bundle.infoDictionary?["CFBundleShortVersionString"] as? String,
              Release.version(number) == Release.version(version) else { throw Failure() }
        _ = try fm.replaceItemAt(app, withItemAt: copy)
    }
}
