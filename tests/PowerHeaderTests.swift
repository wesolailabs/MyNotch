// Opt-in visual test. Run on a desktop Space with AC power and no pointer
// interaction. Captures only this test process's synthetic island, in memory.
import AppKit
import SwiftUI
import ScreenCaptureKit
import IOKit.ps

@MainActor func runTest() async throws {
    guard #available(macOS 14.4, *) else { print("Skip: current-process capture needs 14.4"); return }
    UserDefaults.standard.register(defaults: ["alwaysVisible": true, "notchLanguage": "es",
                                             "haptics": false, "tips": false])
    let model = IslandModel.shared
    let island = IslandController()
    let sys = SystemModel.shared
    var data: [String: Any] = [kIOPSTypeKey: kIOPSInternalBatteryType, kIOPSPowerSourceStateKey: kIOPSBatteryPowerValue,
                              kIOPSMaxCapacityKey: 100, kIOPSCurrentCapacityKey: 100, kIOPSIsChargingKey: false]
    sys.battery = BatteryReading(data)
    Debug.demoMedia(playing: false)
    model.style = .notch
    model.compact = false
    model.userChoseTab = true
    island.warmUp()
    func wait(_ ms: Int) async throws { try await Task.sleep(for: .milliseconds(ms)) }
    try await wait(900)
    let light = LivingLight.shared
    if BatteryReading.current()?.plugged == true && !island.quietForLight && !LivingLight.gentle {
        // Only the preceding on-battery sample is synthetic. Read the actual
        // connected adapter through the same entry point as the IOKit callback.
        SystemMonitor.shared.batteryChanged()
        try await wait(280)
        precondition(light.frames > 0 && model.hud == nil, "missing edge animation before HUD")
        try await wait(750)
        precondition(model.hud == .battery && model.hudCharging, "missing battery at arrival")
        try await wait(950)
        precondition(light.isIdle)
        print("PASS power transition, Metal frames", light.frames)
        try await wait(1300)
    } else { print("Skip power transition: requires AC, visible desktop and motion") }
    data[kIOPSPowerSourceStateKey] = kIOPSACPowerValue
    sys.battery = BatteryReading(data)
    model.geometry = IslandGeometry(hasNotch: true, notchWidth: 185, barHeight: 32)
    let content = try await SCShareableContent.currentProcess
    guard let window = content.windows.first(where: { $0.windowID == island.panel.windowNumber }) else {
        fatalError("test panel not visible")
    }
    let config = SCStreamConfiguration()
    config.width = Int(window.frame.width) * 2
    config.height = Int(window.frame.height) * 2
    config.showsCursor = false
    config.ignoreShadowsSingleWindow = true
    func inspect(_ label: String) async throws -> Bool {
        guard model.mode == .expanded else { return false }
        let img = try await SCScreenshotManager.captureImage(
            contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: config)
        guard model.mode == .expanded else { return false }
        let rep = NSBitmapImageRep(cgImage: img)
        if let folder = ProcessInfo.processInfo.environment["MYNOTCH_QA_DIR"] {
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder + "/" + label + ".png"))
        }
        // Sample only the percentage and pencil interiors, excluding the battery
        // glyph, pin, capsule and tab bar. Coordinates are relative to the right edge.
        let right = rep.pixelsWide / 2 + Int(model.expandedWidth - 2 * model.cardInset)
        func ink(_ range: Range<Int>) -> Int {
            var count = 0
            for y in 83..<117 {
                for dx in range {
                    if let c = rep.colorAt(x: right - dx, y: y)?.usingColorSpace(.sRGB),
                       c.alphaComponent > 0.6 && c.redComponent > 0.45 { count += 1 }
                }
            }
            return count
        }
        let percent = ink(289..<356), pencil = ink(172..<216)
        print(label, "percent", percent, "pencil", pencil)
        precondition(percent > 60 && pencil > 25, "missing header controls")
        return true
    }
    for pass in 1...2 {
        var passed = false
        for _ in 0..<3 {
            island.collapse()
            model.hovering = false
            try await wait(600)
            model.hovering = true
            try await wait(155)
            island.open(.media, pinned: false)
            try await wait(600)
            guard try await inspect("open-\(pass)") else { continue }
            try await wait(2400)
            guard try await inspect("held-\(pass)") else { continue }
            model.select(.focus)
            try await wait(900)
            guard try await inspect("tab-\(pass)") else { continue }
            passed = true
            break
        }
        precondition(passed, "test interrupted by outside clicks")
    }
    print("PASS header after hover, hold, tab selection and reopening")
}
let app = NSApplication.shared
Task { @MainActor in
    do { try await runTest(); exit(0) }
    catch { print(error); exit(1) }
}
app.run()
