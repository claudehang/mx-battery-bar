import Foundation

public enum DeviceKind: Int, Comparable, Sendable {
    case keyboard = 0
    case mouse = 1
    case trackpad = 2
    case other = 3

    public static func < (lhs: DeviceKind, rhs: DeviceKind) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var sfSymbolName: String {
        switch self {
        case .keyboard: return "keyboard"
        case .mouse: return "computermouse"
        case .trackpad: return "rectangle.and.hand.point.up.left"
        case .other: return "bolt.batteryblock"
        }
    }

    public var filledSFSymbolName: String {
        switch self {
        case .keyboard: return "keyboard.fill"
        case .mouse: return "computermouse.fill"
        case .trackpad: return "rectangle.and.hand.point.up.left.fill"
        case .other: return "bolt.batteryblock.fill"
        }
    }

    public var localizedLabel: String {
        switch self {
        case .keyboard: return "键盘"
        case .mouse: return "鼠标"
        case .trackpad: return "触控板"
        case .other: return "外设"
        }
    }

    public static func infer(fromName name: String, hidPrimaryUsage: Int? = nil) -> DeviceKind {
        if let usage = hidPrimaryUsage {
            if usage == 0x06 { return .keyboard }
            if usage == 0x02 { return .mouse }
        }
        let lower = name.lowercased()
        if lower.contains("key") || lower.contains("kbd") || lower.contains("mechanical") || lower.contains("craft") {
            return .keyboard
        }
        if lower.contains("mouse") || lower.contains("master") || lower.contains("anywhere") || lower.contains("lift") || lower.contains("vertical") || lower.contains("ergo") || lower.contains("pebble") {
            return .mouse
        }
        if lower.contains("trackpad") {
            return .trackpad
        }
        return .other
    }
}

public enum BatterySource: String, Sendable {
    case bleGATT = "Bluetooth LE"
    case ioRegistry = "IORegistry"
}

public enum BluetoothAccessState: Equatable, Sendable {
    case unknown
    case poweredOn
    case poweredOff
    case unauthorized
    case unsupported
}

public struct DeviceBattery: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let kind: DeviceKind
    public let percentage: Int
    public let isCharging: Bool?
    public let source: BatterySource
    public let updatedAt: Date

    public init(
        id: String,
        name: String,
        kind: DeviceKind,
        percentage: Int,
        isCharging: Bool? = nil,
        source: BatterySource,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.percentage = max(0, min(100, percentage))
        self.isCharging = isCharging
        self.source = source
        self.updatedAt = updatedAt
    }

    public var normalizedKey: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

public enum BatteryMerger {
    /// Merge readings from multiple sources, deduplicating by normalized device name.
    /// Prefers BLE GATT over IORegistry on tie, and fresher timestamps within the same source.
    public static func merge(_ readings: [DeviceBattery]) -> [DeviceBattery] {
        var byName: [String: DeviceBattery] = [:]
        for item in readings {
            let key = item.normalizedKey
            guard !key.isEmpty else { continue }
            if let existing = byName[key] {
                if shouldReplace(existing: existing, with: item) {
                    byName[key] = item
                }
            } else {
                byName[key] = item
            }
        }
        return byName.values.sorted { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind < rhs.kind
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private static func shouldReplace(existing: DeviceBattery, with candidate: DeviceBattery) -> Bool {
        if existing.source != candidate.source {
            return candidate.source == .bleGATT
        }
        return candidate.updatedAt >= existing.updatedAt
    }
}

public enum BLEPowerStateParser {
    /// Parses BLE GATT Characteristic 0x2A1A (Battery Power State).
    /// Bits 4..5 indicate charging state: 0b10 = not charging, 0b11 = charging.
    public static func parseIsCharging(from data: Data) -> Bool? {
        guard let byte = data.first else { return nil }
        let chargingBits = (byte >> 4) & 0x03
        switch chargingBits {
        case 0b11: return true
        case 0b10: return false
        default: return nil
        }
    }
}
