import Foundation
import IOKit

public struct IORegistrySnapshot: Sendable {
    public let batteries: [DeviceBattery]
    /// Lowercased product name -> HID PrimaryUsage (0x06 keyboard, 0x02 mouse)
    public let hidUsageHints: [String: Int]
}

public enum IORegistryBatteryReader {
    public static func readSnapshot() -> IORegistrySnapshot {
        var batteries: [DeviceBattery] = []
        var usageHints: [String: Int] = [:]

        // 1. Read Apple / standard HID battery properties if present.
        for serviceClass in ["AppleDeviceManagementHIDEventService", "IOHIDDevice"] {
            guard let matching = IOServiceMatching(serviceClass) else { continue }
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            while case let entry = IOIteratorNext(iterator), entry != 0 {
                defer { IOObjectRelease(entry) }

                var unmanagedProps: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(entry, &unmanagedProps, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                      let props = unmanagedProps?.takeRetainedValue() as? [String: Any] else {
                    continue
                }

                guard let product = props["Product"] as? String, !product.isEmpty else {
                    continue
                }
                let transport = (props["Transport"] as? String) ?? ""
                let isBluetooth = transport.localizedCaseInsensitiveContains("bluetooth")

                let primaryUsagePage = props["PrimaryUsagePage"] as? Int
                let primaryUsage = props["PrimaryUsage"] as? Int
                if isBluetooth, primaryUsagePage == 0x01, let usage = primaryUsage, (usage == 0x02 || usage == 0x06) {
                    let key = product.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if usageHints[key] == nil {
                        usageHints[key] = usage
                    }
                }

                if let percent = props["BatteryPercent"] as? Int, (0...100).contains(percent) {
                    let kind = DeviceKind.infer(fromName: product, hidPrimaryUsage: primaryUsagePage == 0x01 ? primaryUsage : nil)
                    let id = (props["DeviceAddress"] as? String) ?? "ioreg-\(product.lowercased())"
                    batteries.append(
                        DeviceBattery(
                            id: id,
                            name: product,
                            kind: kind,
                            percentage: percent,
                            isCharging: nil,
                            source: .ioRegistry,
                            updatedAt: Date()
                        )
                    )
                }
            }
        }

        return IORegistrySnapshot(batteries: batteries, hidUsageHints: usageHints)
    }
}
