import AppKit

// Read-only smoke test. Never launches Glance or opens a camera.
MainActor.assumeIsolated {
    precondition(!GlanceApp.valid(Bundle.main.bundleURL))
    precondition(!GlanceApp.valid(URL(fileURLWithPath: "/nonexistent/Glance.app")))
    if FileManager.default.fileExists(atPath: GlanceApp.location.path) {
        precondition(GlanceApp.valid(GlanceApp.location))
        print("PASS signed Glance")
    }
    precondition(!GlanceApp.shared.busy)
    print("PASS passive startup and rejection of other applications")
}
