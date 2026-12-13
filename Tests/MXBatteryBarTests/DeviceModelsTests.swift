import Foundation
import Testing
@testable import MXBatteryCore

@Suite("DeviceModels Tests")
struct DeviceModelsTests {
    @Test("HID usage takes precedence over device name")
    func inferKindFromHIDUsageTakesPrecedence() {
        #expect(DeviceKind.infer(fromName: "Custom Device", hidPrimaryUsage: 0x06) == .keyboard)
        #expect(DeviceKind.infer(fromName: "Custom Device", hidPrimaryUsage: 0x02) == .mouse)
    }

    @Test("Logitech MX device name inference")
    func inferKindFromLogitechMXNames() {
        #expect(DeviceKind.infer(fromName: "MX KEYS S") == .keyboard)
        #expect(DeviceKind.infer(fromName: "MX Master 4") == .mouse)
        #expect(DeviceKind.infer(fromName: "Magic Trackpad") == .trackpad)
        #expect(DeviceKind.infer(fromName: "Unknown Gadget") == .other)
    }

    @Test("Percentage is clamped to 0...100")
    func percentageClamping() {
        let high = DeviceBattery(id: "1", name: "MX KEYS S", kind: .keyboard, percentage: 150, source: .bleGATT)
        let low = DeviceBattery(id: "2", name: "MX Master 4", kind: .mouse, percentage: -5, source: .bleGATT)
        #expect(high.percentage == 100)
        #expect(low.percentage == 0)
    }

    @Test("Merge deduplicates by name and sorts keyboard before mouse")
    func mergeDeduplicatesAndSortsKeyboardBeforeMouse() {
        let now = Date()
        let earlier = now.addingTimeInterval(-60)

        let mouse = DeviceBattery(id: "m1", name: "MX Master 4", kind: .mouse, percentage: 72, source: .bleGATT, updatedAt: now)
        let kbOld = DeviceBattery(id: "k1", name: "MX KEYS S", kind: .keyboard, percentage: 80, source: .ioRegistry, updatedAt: now)
        let kbBLE = DeviceBattery(id: "k2", name: "mx keys s", kind: .keyboard, percentage: 85, source: .bleGATT, updatedAt: earlier)

        let merged = BatteryMerger.merge([mouse, kbOld, kbBLE])
        #expect(merged.count == 2)
        #expect(merged[0].kind == .keyboard)
        #expect(merged[0].percentage == 85)
        #expect(merged[0].source == .bleGATT)
        #expect(merged[1].kind == .mouse)
        #expect(merged[1].percentage == 72)
    }

    @Test("BLE 0x2A1A battery power state parsing")
    func blePowerStateParser() {
        #expect(BLEPowerStateParser.parseIsCharging(from: Data([0b0011_0000])) == true)
        #expect(BLEPowerStateParser.parseIsCharging(from: Data([0b0010_0000])) == false)
        #expect(BLEPowerStateParser.parseIsCharging(from: Data([0b0000_0000])) == nil)
        #expect(BLEPowerStateParser.parseIsCharging(from: Data()) == nil)
    }
}
