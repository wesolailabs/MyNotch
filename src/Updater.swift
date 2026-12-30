// MyNotch updater. Ed25519 verification is retained as a second integrity check.
//
//  1. Once a day (and on demand) it asks the HTTPS appcast for the latest release.
//  2. If it's newer, it downloads MyNotch.dmg and MyNotch.dmg.sig.
//  3. It checks the DMG against an Ed25519 signature made with the project's
//     private update key (scripts/sign_update.swift). Only builds signed with
//     that key are installed; anything else is refused.
//  4. It mounts the DMG, checks the app inside (bundle id, newer version,
//     intact code signature), then swaps it in when MyNotch quits and relaunches.
//
// The update check sends nothing about you: it's a plain request to GitHub's
// public API.

import AppKit
import CryptoKit
import Observation

@MainActor @Observable
final class Updater {
    static let shared = Updater()

    // Only accept releases signed and configured for this edition.
    static let publicKey = Bundle.main.object(forInfoDictionaryKey: "SolaiUpdatePublicKey") as? String ?? ""
    static let repo = Bundle.main.object(forInfoDictionaryKey: "SolaiUpdateRepository") as? String ?? ""
    static var configured: Bool { !repo.isEmpty && !publicKey.isEmpty }

    enum State: Equatable {
        case idle, checking, upToDate, available(String), downloading(Double), ready(String), failed(String)
    }

    var state: State = .idle
    var notes = ""
    var lastChecked: Date? = UserDefaults.standard.object(forKey: "updateLastChecked") as? Date
    @ObservationIgnored private var staged: URL?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var release: Release?

    struct Release { let version: String; let dmg: URL; let sig: URL; let notes: String; let page: URL? }

    nonisolated static var currentVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    static var autoCheck: Bool { P.bool("updateAutoCheck", true) }
    static var autoInstall: Bool { P.bool("updateAutoDownload", true) }

    // MARK: schedule

    func start() {
        guard Self.configured else { return }
        let t = Timer(timeInterval: 3600, repeats: true) { _ in MainActor.assumeIsolated { Updater.shared.checkIfDue() } }
        t.tolerance = 300
        RunLoop.main.add(t, forMode: .common)
        timer = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self.checkIfDue() }
    }

    private func checkIfDue() {
        guard Updater.autoCheck else { return }
        if let last = lastChecked, Date().timeIntervalSince(last) < 20 * 3600 { return }
        check(userInitiated: false)
    }

    // MARK: check

    func check(userInitiated: Bool) {
        guard Self.configured else { return }
        if case .checking = state { return }
        if case .downloading = state { return }
        if case .ready = state { return }
        state = .checking
        Task {
            do {
                let r = try await Updater.latestRelease()
                lastChecked = Date()
                UserDefaults.standard.set(lastChecked, forKey: "updateLastChecked")
                guard let r, Updater.isNewer(r.version, than: Updater.currentVersion) else {
                    state = userInitiated ? .upToDate : .idle
                    return
                }
                release = r
                notes = r.notes
                state = .available(r.version)
                if Updater.autoInstall || userInitiated { download() }
            } catch {
                state = userInitiated ? .failed(error.localizedDescription) : .idle
            }
        }
    }

    /// The feed is an HTTPS MyNotch RSS appcast XML file. The signed DMG is verified with the pinned Ed25519 key.
    static func latestRelease() async throws -> Release? {
        let feed = UserDefaults.standard.string(forKey: "updateFeedURL").flatMap(URL.init(string:))
            ?? URL(string: "https://github.com/\(repo)/releases/latest/download/appcast.xml")!
        guard feed.scheme?.lowercased() == "https" else { throw UpdateError.message(L("The update feed must use HTTPS.")) }
        var req = URLRequest(url: feed, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        req.setValue("application/rss+xml, application/xml;q=0.9", forHTTPHeaderField: "Accept")
        req.setValue("MyNotch/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200, data.count < 1_000_000 else {
            throw UpdateError.message(L("The update feed couldn't be loaded."))
        }
        let parser = AppcastReader(data: data, repo: repo)
        guard parser.parse(), let r = parser.release else { throw UpdateError.message(L("The update feed is invalid.")) }
        return r
    }

    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    // MARK: download and verify

    func download() {
        guard let r = release, !installing else { return }
        if case .downloading = state { return }
        if case .ready = state { return }
        state = .downloading(0)
        Task {
            do {
                let dir = try Updater.workDir()
                let sigData = try await Updater.fetch(r.sig, maxBytes: 4096)
                let dmgURL = dir.appendingPathComponent("MyNotch-\(r.version).dmg")
                try await Updater.fetchFile(r.dmg, to: dmgURL) { p in
                    Task { @MainActor in
                        if case .downloading(let old) = Updater.shared.state, p > old {
                            Updater.shared.state = .downloading(p)
                        }
                    }
                }
                let key = Updater.publicKey
                let app = try await Task.detached(priority: .utility) {
                    guard Updater.verify(file: dmgURL, signature: sigData, publicKey: key) else {
                        try? FileManager.default.removeItem(at: dmgURL)
                        throw UpdateError.message(L("The download didn't match MyNotch's signature, so it wasn't installed."))
                    }
                    return try Updater.extract(dmgURL, into: dir, expecting: r.version)
                }.value
                staged = app
                state = .ready(r.version)
                LiveCenter.shared.post(title: (NotchLanguage.spanish ? "MyNotch \(r.version) está listo" : "MyNotch \(r.version) is ready"), detail: L("It installs the next time MyNotch restarts."), kind: "download", notify: false)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    static func workDir() throws -> URL {
        let dir = P.support("Updates")
        try? FileManager.default.removeItem(at: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return dir
    }

    static func fetch(_ url: URL, maxBytes: Int) async throws -> Data {
        let (data, resp) = try await URLSession.shared.data(from: url)
        guard (resp as? HTTPURLResponse)?.statusCode == 200, data.count <= maxBytes else { throw UpdateError.message(L("Couldn't download the update.")) }
        return data
    }

    /// Downloads to disk with the system's download task (progress via KVO).
    static func fetchFile(_ url: URL, to dest: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        let (tmp, resp): (URL, URLResponse) = try await withCheckedThrowingContinuation { c in
            let task = URLSession.shared.downloadTask(with: url) { tmp, resp, error in
                if let error { c.resume(throwing: error); return }
                guard let tmp, let resp else { c.resume(throwing: UpdateError.message(L("Couldn't download the update."))); return }
                // The temporary file is deleted when this handler returns, so move it now.
                let keep = dest.deletingLastPathComponent().appendingPathComponent(UUID().uuidString)
                do { try FileManager.default.moveItem(at: tmp, to: keep); c.resume(returning: (keep, resp)) }
                catch { c.resume(throwing: error) }
            }
            let observation = task.progress.observe(\.fractionCompleted) { p, _ in progress(p.fractionCompleted) }
            objc_setAssociatedObject(task, &progressKey, observation, .OBJC_ASSOCIATION_RETAIN)
            task.resume()
        }
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { try? FileManager.default.removeItem(at: tmp); throw UpdateError.message(L("Couldn't download the update.")) }
        let size = (try? FileManager.default.attributesOfItem(atPath: tmp.path)[.size] as? Int) ?? 0
        guard size > 0, size < 500_000_000 else { try? FileManager.default.removeItem(at: tmp); throw UpdateError.message(L("The update is unexpectedly large.")) }
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tmp, to: dest)
        progress(1)
    }

    /// Ed25519 over the whole DMG. The .sig file holds the base64 signature.
    static func verify(file: URL, signature sigData: Data) -> Bool {
        verify(file: file, signature: sigData, publicKey: publicKey)
    }

    nonisolated static func verify(file: URL, signature sigData: Data, publicKey encodedKey: String) -> Bool {
        guard let keyData = Data(base64Encoded: encodedKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              let sigText = String(data: sigData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let sig = Data(base64Encoded: sigText),
              let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return false }
        return key.isValidSignature(sig, for: data)
    }

    /// Mounts the DMG and copies out MyNotch.app after checking it.
    nonisolated static func extract(_ dmg: URL, into dir: URL, expecting version: String) throws -> URL {
        let mount = dir.appendingPathComponent("mnt")
        try FileManager.default.createDirectory(at: mount, withIntermediateDirectories: true)
        try run("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path])
        defer { try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }
        let source = mount.appendingPathComponent("MyNotch.app")
        guard let info = NSDictionary(contentsOf: source.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              let v = info["CFBundleShortVersionString"] as? String, v == version, isNewer(v, than: currentVersion)
        else { throw UpdateError.message(L("The update wasn't a newer MyNotch.")) }
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", source.path])
        let staged = dir.appendingPathComponent("MyNotch.app")
        try run("/usr/bin/ditto", [source.path, staged.path])
        return staged
    }

    nonisolated private static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw UpdateError.message((NotchLanguage.spanish ? "Ha fallado la actualización (\((tool as NSString).lastPathComponent))." : "Update step failed (\((tool as NSString).lastPathComponent)).")) }
    }

    // MARK: install

    // Prepare everything on the destination volume before touching the live app.
    // If restoration fails, leave the original in the unique swap folder.
    static var installScript: String {
        """
        #!/bin/sh
        while /bin/kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done
        DEST="$1"; NEW="$2"
        [ -d "$DEST" ] && [ -d "$NEW" ] || exit 1
        DIR=$(/usr/bin/dirname "$DEST") || exit 1
        SWAP=$(/usr/bin/mktemp -d "$DIR/.MyNotch.XXXXXXXX") || exit 1
        if ! /usr/bin/ditto "$NEW" "$SWAP/new.app" || ! /usr/bin/codesign --verify --deep --strict "$SWAP/new.app"; then
          /bin/rm -rf "$SWAP"
          exit 1
        fi
        if ! /bin/mv "$DEST" "$SWAP/original.app"; then
          exit 1
        fi
        if ! /bin/mv "$SWAP/new.app" "$DEST"; then
          [ ! -e "$DEST" ] && /bin/mv "$SWAP/original.app" "$DEST" || exit 1
          /bin/rm -rf "$SWAP"
          [ "$3" = "relaunch" ] && /usr/bin/open "$DEST"
          exit 1
        fi
        /bin/rm -rf "$SWAP" "$NEW"
        [ "$3" = "relaunch" ] && /usr/bin/open "$DEST"
        exit 0
        """
    }

    @ObservationIgnored private var installing = false

    /// Swaps the staged app in after MyNotch quits, then (optionally) opens it.
    func installAndRelaunch(relaunch: Bool = true) {
        guard let staged, !installing else { return }
        let dest = Bundle.main.bundleURL
        guard FileManager.default.isWritableFile(atPath: dest.deletingLastPathComponent().path) else {
            // Can't write next to the app (e.g. installed by another user): open the DMG instead.
            NSWorkspace.shared.activateFileViewerSelecting([staged])
            state = .failed(L("MyNotch can't replace itself here. Drag the new MyNotch into Applications."))
            return
        }
        let script = Self.installScript
        let scriptURL = staged.deletingLastPathComponent().appendingPathComponent("install.sh")
        do {
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = [scriptURL.path, dest.path, staged.path, relaunch ? "relaunch" : "quit"]
            try p.run()
            installing = true
            if relaunch { NSApp.terminate(nil) }
        } catch {
            NSLog("MyNotch updater: couldn't start installer: \(error)")
            state = .failed(L("Couldn't start the installer."))
        }
    }

    /// If an update is staged when MyNotch quits, swap it in (no relaunch).
    func installOnQuitIfReady() {
        if let path = UserDefaults.standard.string(forKey: "updateDebugLog") {
            try? "quit state=\(state) staged=\(staged?.path ?? "none") auto=\(Updater.autoInstall) installing=\(installing)\n".write(toFile: path, atomically: true, encoding: .utf8)
        }
        guard case .ready = state, staged != nil, Updater.autoInstall, !installing else { return }
        installAndRelaunch(relaunch: false)
    }
}

nonisolated(unsafe) private var progressKey: UInt8 = 0


/// Reads the first release item from the public, static Sparkle-style RSS feed.
final class AppcastReader: NSObject, XMLParserDelegate {
    private let data: Data
    private let repo: String
    private var inItem = false
    private var current = ""
    private var title = ""
    private var descriptionText = ""
    private var enclosure: (url: String, signature: String)?
    private var foundRelease = false
    var release: Updater.Release?

    init(data: Data, repo: String) { self.data = data; self.repo = repo }
    func parse() -> Bool {
        let parser = XMLParser(data: data)
        parser.delegate = self
        return parser.parse()
    }
    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName qName: String?, attributes: [String : String] = [:]) {
        let element = qName ?? name
        if element == "item" { inItem = true; title = ""; descriptionText = ""; enclosure = nil }
        guard inItem else { return }
        current = element
        if element == "enclosure", let url = attributes["url"], let sig = attributes["mynotch:signatureURL"] {
            enclosure = (url, sig)
        }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inItem else { return }
        if current == "title" { title += string }
        if current == "description" { descriptionText += string }
    }
    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        guard inItem, current == "description", let value = String(data: CDATABlock, encoding: .utf8) else { return }
        descriptionText += value
    }
    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        let element = qName ?? name
        if element == "item" {
            inItem = false
            guard !foundRelease, let enclosure,
                  let dmg = URL(string: enclosure.url), dmg.scheme == "https",
                  let sig = URL(string: enclosure.signature), sig.scheme == "https" else { return }
            var version = title.trimmingCharacters(in: .whitespacesAndNewlines)
            if version.hasPrefix("MyNotch ") { version.removeFirst("MyNotch ".count) }
            if version.hasPrefix("v") { version.removeFirst() }
            let page = URL(string: "https://github.com/\(repo)/releases")
            release = Updater.Release(version: version, dmg: dmg, sig: sig, notes: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines), page: page)
            foundRelease = true
        }
        if current == element { current = "" }
    }
}

enum UpdateError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let m) = self { return m }; return nil }
}
