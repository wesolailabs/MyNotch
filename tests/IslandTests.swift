import AppKit
import IOKit.ps

var failures = 0
func check(_ ok: Bool, _ message: String) {
    print(ok ? "ok  \(message)" : "FAIL  \(message)")
    if !ok { failures += 1 }
}

MainActor.assumeIsolated {
    let bounds = CGRect(x: 0, y: 0, width: 1512, height: 982)
    func window(_ rect: CGRect, pid: Int32 = 23, alpha: Double = 1, menu: Bool = false) -> [String: Any] {
        [kCGWindowBounds as String: rect.dictionaryRepresentation, kCGWindowOwnerPID as String: pid,
         kCGWindowLayer as String: menu ? CGWindowLevelForKey(.mainMenuWindow) : 0,
         kCGWindowAlpha as String: alpha, kCGWindowOwnerName as String: menu ? "Window Server" : "App"]
    }
    @MainActor func full(_ windows: [[String: Any]], hidden: Bool = false) -> Bool {
        IslandController.isFullscreen(windows, on: bounds, ownPID: 42, hidesMenuBar: hidden)
    }
    let top = CGRect(x: 0, y: 0, width: 1512, height: 33)
    let menu = window(top, menu: true)
    let desktop = window(CGRect(x: 0, y: 33, width: 1512, height: 949))
    check(!full([menu, desktop, window(bounds)]), "background overlay behind maximized window")
    check(full([window(bounds), desktop]), "foreground full-screen movie")
    check(full([window(top)]), "full-screen browser tab strip")
    check(!full([menu, window(top)]), "menu without window title still counts")
    check(!full([window(top)], hidden: true), "auto-hidden menu does not imply full screen")
    check(!full([window(bounds, pid: 42), window(bounds, alpha: 0),
                 window(bounds.offsetBy(dx: bounds.width, dy: 0))]), "own, transparent and other-display windows")
    var sample: [String: Any] = [kIOPSTypeKey: kIOPSInternalBatteryType, kIOPSPowerSourceStateKey: kIOPSACPowerValue,
        kIOPSMaxCapacityKey: 100, kIOPSCurrentCapacityKey: 29, kIOPSIsChargingKey: true]
    var fullBattery = sample
    fullBattery[kIOPSCurrentCapacityKey] = 100
    fullBattery[kIOPSIsChargingKey] = false
    check(BatteryReading(fullBattery)?.plugged == true, "plugged even at 100% and not charging")
    let plugged = BatteryReading(sample)!
    check(plugged.level == 29 && plugged.charging && plugged.plugged, "accurate charging percentage")
    sample[kIOPSPowerSourceStateKey] = kIOPSBatteryPowerValue
    let unplugged = BatteryReading(sample)!
    check(!unplugged.charging && !unplugged.plugged, "no stale charge flag after unplugging")
    for key in [kIOPSCurrentCapacityKey, kIOPSMaxCapacityKey, kIOPSPowerSourceStateKey, kIOPSTypeKey] {
        var copy = sample
        copy[key] = nil
        check(BatteryReading(copy) == nil, "incomplete reading rejected (\(key))")
    }
    sample[kIOPSTypeKey] = kIOPSUPSType
    check(BatteryReading(sample) == nil, "ignore UPS")
    sample[kIOPSTypeKey] = kIOPSInternalBatteryType
    sample[kIOPSMaxCapacityKey] = 0
    check(BatteryReading(sample) == nil, "reject zero capacity")
    let rect = CGRect(x: 27, y: 78, width: 460, height: 104)
    for (x, y, expected) in [(40, 100, DragZone.shelf as DragZone?), (400, 100, .drop), (257, 100, nil), (40, 40, nil), (510, 110, nil)] {
        check(DragTargets.zone(at: CGPoint(x: x, y: y), in: rect) == expected, "drag target \(x),\(y)")
    }
}
exit(failures == 0 ? 0 : 1)
