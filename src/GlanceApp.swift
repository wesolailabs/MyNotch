import AppKit
import SwiftUI
import Security
import Observation

// Only manage the external application's lifecycle. No Glance settings or secrets.
@MainActor @Observable
final class GlanceApp {
    static let shared = GlanceApp()
    static let location = URL(fileURLWithPath: "/Applications/Glance.app")
    private var owned: NSRunningApplication?
    private(set) var busy = false
    private(set) var error: String?
    var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.jonathan.glance")
            .first { !$0.isTerminated && $0.bundleURL?.standardizedFileURL == Self.location.standardizedFileURL }
    }
    nonisolated static func valid(_ location: URL) -> Bool {
        var code: SecStaticCode?
        var rule: SecRequirement?
        let requirement = #"anchor apple generic and identifier "com.jonathan.glance" and certificate leaf[subject.OU] = "99KWT739F7""#
        let flags = SecCSFlags(rawValue: 0)
        guard SecStaticCodeCreateWithPath(location as CFURL, flags, &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(requirement as CFString, flags, &rule) == errSecSuccess, let rule
        else { return false }
        return SecStaticCodeCheckValidity(code, flags, rule) == errSecSuccess
    }
    func open() {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            let url = Self.location
            guard await Task.detached(operation: { Self.valid(url) }).value else {
                error = L("Check the signed copy of Glance in Applications.")
                return
            }
            guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.jonathan.glance").allSatisfy({ $0.bundleURL?.standardizedFileURL == url.standardizedFileURL }) else {
                error = L("Close the other copy of Glance first.")
                return
            }
            let alreadyOpen = running != nil
            do {
                let app = try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
                guard running?.processIdentifier == app.processIdentifier else { throw CocoaError(.fileReadUnknown) }
                if !alreadyOpen { owned = app }
            } catch { self.error = L("Could not open Glance.") }
        }
    }
    func closeOwned() { _ = owned?.terminate() }
    func stop() {
        guard !busy, let app = running else { return }
        busy = true
        error = nil
        _ = app.terminate()
        Task {
            try? await Task.sleep(for: .seconds(2))
            if running != nil { error = L("Glance is still running. Quit it from its menu.") }
            busy = false
        }
    }
}

struct GlancePane: View {
    private let app = GlanceApp.shared
    @State private var active = false
    var body: some View {
        Form {
            Section {
                Text(verbatim: "Face Unlock, powered by Glance").font(.title2.bold())
                Text(L("Glance facial unlock warning")).fixedSize(horizontal: false, vertical: true)
                Text(L("Glance manages enrollment and unlocking separately. MyNotch cannot confirm whether unlocking is enabled.")).foregroundStyle(.secondary)
                LabeledContent("Glance", value: active ? L("Running") : L("Not running"))
                HStack {
                    Button(L("Open Glance")) { app.open() }.buttonStyle(.borderedProminent)
                    if active { Button(L("Quit Glance")) { app.stop() } }
                    if app.busy { ProgressView().controlSize(.small) }
                }.disabled(app.busy)
                if let error = app.error { Text(error).foregroundStyle(.orange) }
            }
            Section {
                Link("Glance · © 2026 Jonathan Zhou · MIT", destination: URL(string:"https://github.com/jonnyoo/glance/blob/v1.3.0/LICENSE")!)
            }
        }
        .formStyle(.grouped)
        .onAppear { active = app.running != nil }
        .onChange(of: app.busy) { active = app.running != nil }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in active = app.running != nil }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in active = app.running != nil }
    }
}
