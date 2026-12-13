import AppKit
import Foundation
import MXBatteryCore

if CommandLine.arguments.contains("--probe") {
    let manager = BatteryManager()
    var lastDevices: [DeviceBattery] = []
    var lastState: BluetoothAccessState = .unknown

    manager.onUpdate = { devices, state in
        lastDevices = devices
        lastState = state
        if state == .unauthorized {
            print("Bluetooth state: unauthorized (grant Bluetooth access in System Settings -> Privacy & Security -> Bluetooth)")
            CFRunLoopStop(CFRunLoopGetMain())
        }
    }

    manager.start(interval: 60)
    RunLoop.main.run(until: Date().addingTimeInterval(3.0))

    if lastDevices.isEmpty {
        print("No battery readings received (Bluetooth state: \(lastState)).")
    } else {
        print("Detected devices (\(lastDevices.count)):")
        for d in lastDevices {
            let charge = d.isCharging.map { $0 ? " [charging]" : "" } ?? ""
            print("  - \(d.name) (\(d.kind.localizedLabel)): \(d.percentage)%\(charge) via \(d.source.rawValue)")
        }
    }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
